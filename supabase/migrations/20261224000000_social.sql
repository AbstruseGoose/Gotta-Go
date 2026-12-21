-- =====================================================================
-- GottaGo v3.4: photo details, check-ins, writing on the stall
--
--   * Photos keep the details read from the picture itself: when it was
--     taken, the camera, where (if the phone recorded it) and its size.
--   * Check-ins: tap "I'm here" at a bathroom (on site, once every 4 hours)
--     and every bathroom page shows its visit tally.
--   * Writing on the stall: short comments anyone signed in can leave on a
--     bathroom. They can be reported (into the moderation pool) and staff
--     can hide them.
--
-- Run after 20261223000000_mod_queue.sql.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Photo details
-- ---------------------------------------------------------------------
alter table public.photos
  add column if not exists taken_at  timestamptz,
  add column if not exists camera    text check (char_length(camera) <= 80),
  add column if not exists photo_lat double precision check (photo_lat between -90 and 90),
  add column if not exists photo_lng double precision check (photo_lng between -180 and 180),
  add column if not exists width     integer check (width > 0),
  add column if not exists height    integer check (height > 0);

-- A "taken" date from the future (wrong camera clock) isn't believable.
create or replace function public.tidy_photo_details()
returns trigger language plpgsql as $$
begin
  if new.taken_at is not null and (new.taken_at > now() + interval '1 day' or new.taken_at < '1990-01-01') then
    new.taken_at := null;
  end if;
  return new;
end $$;

create trigger photos_tidy before insert or update on public.photos
  for each row execute function public.tidy_photo_details();

-- ---------------------------------------------------------------------
-- Check-ins
-- ---------------------------------------------------------------------
create table public.checkins (
  id           bigint generated always as identity primary key,
  bathroom_id  uuid not null references public.bathrooms (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  created_at   timestamptz not null default now()
);

create index checkins_bathroom_idx on public.checkins (bathroom_id, created_at desc);
create index checkins_user_idx on public.checkins (user_id, bathroom_id, created_at desc);

alter table public.checkins enable row level security;
create policy "own check-ins" on public.checkins
  for select to authenticated using (user_id = auth.uid() or public.is_staff());
grant select on public.checkins to authenticated;

-- "I'm here." Needs to be within ~150 m (moderators and admins excepted),
-- and counts once every 4 hours per bathroom.
create or replace function public.check_in(p_bathroom uuid, p_lat double precision, p_lng double precision)
returns void language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  b public.bathrooms;
  last timestamptz;
begin
  if me is null then raise exception 'Sign in to check in'; end if;
  select * into b from public.bathrooms where id = p_bathroom and status <> 'hidden';
  if not found then raise exception 'That bathroom isn''t on the map'; end if;
  if not public.user_is_staff(me) then
    if p_lat is null or p_lng is null then raise exception 'Turn on location to check in'; end if;
    if extensions.st_distance(b.location,
         extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography) > 150 then
      raise exception 'You need to be at the bathroom to check in';
    end if;
  end if;
  select max(created_at) into last from public.checkins where user_id = me and bathroom_id = p_bathroom;
  if last is not null and last > now() - interval '4 hours' then
    raise exception 'You already checked in here. Try again later.';
  end if;
  insert into public.checkins (bathroom_id, user_id) values (p_bathroom, me);
end $$;

-- The tally for a bathroom page.
create or replace function public.bathroom_visits(p_bathroom uuid)
returns table (visits bigint, visitors bigint, mine bigint, my_last timestamptz, last_visit timestamptz)
language sql stable security definer set search_path = public as $$
  select count(*),
         count(distinct user_id),
         count(*) filter (where user_id = auth.uid()),
         max(created_at) filter (where user_id = auth.uid()),
         max(created_at)
    from public.checkins
   where bathroom_id = p_bathroom
$$;

grant execute on function public.check_in, public.bathroom_visits to authenticated;
grant execute on function public.bathroom_visits to anon;

-- ---------------------------------------------------------------------
-- Writing on the stall
-- ---------------------------------------------------------------------
create table public.stall_notes (
  id           uuid primary key default gen_random_uuid(),
  bathroom_id  uuid not null references public.bathrooms (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  body         text not null check (char_length(btrim(body)) between 1 and 280),
  ink          smallint not null default 0 check (ink between 0 and 7),
  is_hidden    boolean not null default false,
  created_at   timestamptz not null default now()
);

create index stall_notes_bathroom_idx on public.stall_notes (bathroom_id, created_at desc);

create or replace function public.guard_stall_note()
returns trigger language plpgsql as $$
begin
  if auth.uid() is null then return new; end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.is_hidden := false;
    new.body := btrim(new.body);
    if (select count(*) from public.stall_notes
         where user_id = auth.uid() and created_at > now() - interval '1 hour') >= 10 then
      raise exception 'Slow down — 10 notes an hour';
    end if;
  elsif not public.is_staff() then
    raise exception 'Only moderators can edit notes';
  end if;
  return new;
end $$;

create trigger stall_notes_guard before insert or update on public.stall_notes
  for each row execute function public.guard_stall_note();

alter table public.stall_notes enable row level security;
create policy "notes readable" on public.stall_notes
  for select using (not is_hidden or user_id = auth.uid() or public.is_staff());
create policy "signed-in users write" on public.stall_notes
  for insert to authenticated with check (user_id = auth.uid());
create policy "staff hide notes" on public.stall_notes
  for update to authenticated using (public.is_staff());
create policy "own or staff delete notes" on public.stall_notes
  for delete to authenticated using (user_id = auth.uid() or public.is_staff());
grant select on public.stall_notes to anon, authenticated;
grant insert, update, delete on public.stall_notes to authenticated;

-- Reports can point at a note; the pool shows them like any other report.
alter table public.reports add column if not exists stall_note_id uuid
  references public.stall_notes (id) on delete cascade;
alter table public.reports drop constraint if exists reports_check;
alter table public.reports add constraint reports_check
  check (num_nonnulls(bathroom_id, review_id, photo_id, stall_note_id) >= 1);

create or replace function public.queue_report()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.mod_queue (kind, report_id, bathroom_id)
  values ('report', new.id,
          coalesce(new.bathroom_id,
                   (select bathroom_id from public.reviews where id = new.review_id),
                   (select bathroom_id from public.photos where id = new.photo_id),
                   (select bathroom_id from public.stall_notes where id = new.stall_note_id)));
  return null;
end $$;

-- A report on a note can hide the note itself.
create or replace function public.finish_queue_item(p_id bigint, p_action text)
returns void language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  q public.mod_queue;
  note uuid;
begin
  if not public.is_staff() then raise exception 'Moderators only'; end if;
  select * into q from public.mod_queue where id = p_id for update;
  if not found or q.status = 'done' then raise exception 'That one''s already been handled'; end if;
  if q.status = 'claimed' and q.claimed_by <> me and q.claimed_at >= now() - public.claim_timeout()
     and not public.is_admin() then
    raise exception 'Someone else is working on that one';
  end if;
  update public.mod_queue set status = 'claimed', claimed_by = me, claimed_at = now() where id = p_id;

  if q.kind = 'new_bathroom' then
    if p_action = 'verify' then
      perform public.verify_bathroom(q.bathroom_id);
    elsif p_action = 'hide' then
      perform set_config('gottago.system_write', 'on', true);
      update public.bathrooms set status = 'hidden' where id = q.bathroom_id;
      perform set_config('gottago.system_write', 'off', true);
    else
      raise exception 'Unknown action %', p_action;
    end if;
  else
    if p_action = 'hide' then
      if q.bathroom_id is null then raise exception 'Nothing to hide'; end if;
      perform set_config('gottago.system_write', 'on', true);
      update public.bathrooms set status = 'hidden' where id = q.bathroom_id;
      perform set_config('gottago.system_write', 'off', true);
      update public.reports set status = 'resolved' where id = q.report_id;
    elsif p_action = 'hide_note' then
      select stall_note_id into note from public.reports where id = q.report_id;
      if note is null then raise exception 'That report isn''t about a note'; end if;
      update public.stall_notes set is_hidden = true where id = note;
      update public.reports set status = 'resolved' where id = q.report_id;
    elsif p_action in ('resolve', 'dismiss') then
      update public.reports set status = case p_action when 'resolve' then 'resolved' else 'dismissed' end::public.report_status
       where id = q.report_id;
    else
      raise exception 'Unknown action %', p_action;
    end if;
  end if;
  perform public.close_queue_item(p_id, p_action);
end $$;
