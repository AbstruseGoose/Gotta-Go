-- =====================================================================
-- GottaGo v3.3: moderation pool
--
-- New unverified bathrooms and new reports land in one shared pool that
-- every moderator and admin sees. The first one to pick an item up claims
-- it, and it leaves everyone else's list. Finishing it (verify / hide /
-- resolve / dismiss) closes it; letting go puts it back. A claim left
-- untouched for 30 minutes goes back into the pool by itself.
--
-- Bathrooms added by moderators and admins are verified straight away
-- and skip the pool.
-- =====================================================================

create table public.mod_queue (
  id           bigint generated always as identity primary key,
  kind         text not null check (kind in ('new_bathroom', 'report')),
  bathroom_id  uuid references public.bathrooms (id) on delete cascade,
  report_id    uuid unique references public.reports (id) on delete cascade,
  status       text not null default 'open' check (status in ('open', 'claimed', 'done')),
  claimed_by   uuid references public.profiles (id) on delete set null,
  claimed_at   timestamptz,
  done_by      uuid references public.profiles (id) on delete set null,
  done_at      timestamptz,
  outcome      text,
  created_at   timestamptz not null default now(),
  check ((kind = 'new_bathroom' and bathroom_id is not null) or (kind = 'report' and report_id is not null))
);

create unique index mod_queue_one_new_bathroom on public.mod_queue (bathroom_id) where kind = 'new_bathroom';
create index mod_queue_status_idx on public.mod_queue (status, created_at);

alter table public.mod_queue enable row level security;
create policy "staff read the pool" on public.mod_queue
  for select to authenticated using (public.is_staff());
grant select on public.mod_queue to authenticated;

-- How long a claim holds before the item goes back in the pool.
create or replace function public.claim_timeout()
returns interval language sql immutable as $$ select interval '30 minutes' $$;

-- ---------------------------------------------------------------------
-- Filling the pool
-- ---------------------------------------------------------------------
create or replace function public.queue_new_bathroom()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.user_is_staff(new.created_by) then
    -- Staff adds are trusted: verified on the spot.
    perform set_config('gottago.system_write', 'on', true);
    update public.bathrooms set verified_at = now() where id = new.id and verified_at is null;
    perform set_config('gottago.system_write', 'off', true);
  elsif new.verified_at is null then
    insert into public.mod_queue (kind, bathroom_id) values ('new_bathroom', new.id)
    on conflict do nothing;
  end if;
  return null;
end $$;

create trigger bathrooms_queue after insert on public.bathrooms
  for each row execute function public.queue_new_bathroom();

create or replace function public.queue_report()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.mod_queue (kind, report_id, bathroom_id)
  values ('report', new.id,
          coalesce(new.bathroom_id,
                   (select bathroom_id from public.reviews where id = new.review_id),
                   (select bathroom_id from public.photos where id = new.photo_id)));
  return null;
end $$;

create trigger reports_queue after insert on public.reports
  for each row execute function public.queue_report();

-- Close items however they get handled (from the pool, or from the
-- bathroom page's Verify button, or a report closed elsewhere).
create or replace function public.close_queue_item(p_id bigint, p_outcome text)
returns void language sql security definer set search_path = public as $$
  update public.mod_queue
     set status = 'done', outcome = p_outcome, done_by = coalesce(auth.uid(), claimed_by), done_at = now()
   where id = p_id and status <> 'done'
$$;

create or replace function public.queue_on_bathroom_change()
returns trigger language plpgsql security definer set search_path = public as $$
declare q bigint;
begin
  select id into q from public.mod_queue where kind = 'new_bathroom' and bathroom_id = new.id and status <> 'done';
  if q is null then return null; end if;
  if new.verified_at is not null and old.verified_at is null then
    perform public.close_queue_item(q, 'verified');
  elsif new.status = 'hidden' and old.status is distinct from 'hidden' then
    perform public.close_queue_item(q, 'hidden');
  end if;
  return null;
end $$;

create trigger bathrooms_queue_close after update on public.bathrooms
  for each row execute function public.queue_on_bathroom_change();

create or replace function public.queue_on_report_change()
returns trigger language plpgsql security definer set search_path = public as $$
declare q bigint;
begin
  if new.status <> 'open' and old.status = 'open' then
    select id into q from public.mod_queue where report_id = new.id and status <> 'done';
    if q is not null then perform public.close_queue_item(q, new.status::text); end if;
  end if;
  return null;
end $$;

create trigger reports_queue_close after update on public.reports
  for each row execute function public.queue_on_report_change();

-- ---------------------------------------------------------------------
-- Working the pool
-- ---------------------------------------------------------------------

-- Take an item. Fails if someone else got there first.
create or replace function public.claim_queue_item(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  who text;
begin
  if not public.is_staff() then raise exception 'Moderators only'; end if;
  update public.mod_queue
     set status = 'claimed', claimed_by = me, claimed_at = now()
   where id = p_id
     and (status = 'open'
          or (status = 'claimed' and (claimed_by = me or claimed_at < now() - public.claim_timeout())));
  if found then return; end if;
  select coalesce(p.username, 'someone') into who
    from public.mod_queue q left join public.profiles p on p.id = coalesce(q.done_by, q.claimed_by)
   where q.id = p_id;
  raise exception '% already has this one', coalesce(who, 'Someone');
end $$;

-- Put it back in the pool.
create or replace function public.release_queue_item(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_staff() then raise exception 'Moderators only'; end if;
  update public.mod_queue set status = 'open', claimed_by = null, claimed_at = null
   where id = p_id and status = 'claimed' and (claimed_by = auth.uid() or public.is_admin());
end $$;

-- Finish an item.
--   new bathroom: 'verify' | 'hide'
--   report:       'resolve' | 'dismiss' | 'hide' (hide the bathroom and resolve)
create or replace function public.finish_queue_item(p_id bigint, p_action text)
returns void language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  q public.mod_queue;
begin
  if not public.is_staff() then raise exception 'Moderators only'; end if;
  select * into q from public.mod_queue where id = p_id for update;
  if not found or q.status = 'done' then raise exception 'That one''s already been handled'; end if;
  if q.status = 'claimed' and q.claimed_by <> me and q.claimed_at >= now() - public.claim_timeout()
     and not public.is_admin() then
    raise exception 'Someone else is working on that one';
  end if;
  -- Taking action counts as claiming it.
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
    elsif p_action in ('resolve', 'dismiss') then
      update public.reports set status = case p_action when 'resolve' then 'resolved' else 'dismissed' end::public.report_status
       where id = q.report_id;
    else
      raise exception 'Unknown action %', p_action;
    end if;
  end if;
  -- The triggers above usually close it; make sure.
  perform public.close_queue_item(p_id, p_action);
end $$;

grant execute on function public.claim_queue_item, public.release_queue_item, public.finish_queue_item
  to authenticated;
revoke execute on function public.close_queue_item from anon, authenticated, public;

-- ---------------------------------------------------------------------
-- Everything waiting right now
-- ---------------------------------------------------------------------
insert into public.mod_queue (kind, bathroom_id, created_at)
select 'new_bathroom', b.id, b.created_at
  from public.bathrooms b
 where b.verified_at is null and b.status <> 'hidden' and not public.user_is_staff(b.created_by)
on conflict do nothing;

insert into public.mod_queue (kind, report_id, bathroom_id, created_at)
select 'report', r.id,
       coalesce(r.bathroom_id,
                (select bathroom_id from public.reviews where id = r.review_id),
                (select bathroom_id from public.photos where id = r.photo_id)),
       r.created_at
  from public.reports r
 where r.status = 'open'
on conflict do nothing;

-- Live updates, so a claimed item vanishes from everyone's list at once.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.mod_queue;
  end if;
end $$;
