-- =====================================================================
-- GottaGo — schema v2: players
--   * unique usernames (replace free-text display names)
--   * toilet avatars: model + colour + add-on + backdrop
--   * points (GasBuddy-style): earned for contributions, spent on unlocks
--   * points ledger for history and weekly / monthly leaderboards
-- Run after 20261217000000_init.sql.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Usernames
-- ---------------------------------------------------------------------
alter table public.profiles add column username text;

-- Turn any text into a valid username stem: letters, digits, underscore.
create or replace function public.username_stem(raw text)
returns text language sql immutable as $$
  select left(coalesce(nullif(regexp_replace(coalesce(raw, ''), '[^A-Za-z0-9_]', '', 'g'), ''), 'Flusher'), 16)
$$;

-- A free username based on `raw`, adding digits if needed.
create or replace function public.unique_username(raw text)
returns text language plpgsql volatile set search_path = public as $$
declare
  stem text := public.username_stem(raw);
  candidate text := stem;
begin
  if char_length(candidate) < 3 then
    candidate := candidate || floor(random() * 9000 + 1000)::int;
  end if;
  while exists (select 1 from public.profiles where lower(username) = lower(candidate)) loop
    candidate := left(stem, 15) || floor(random() * 9000 + 1000)::int;
  end loop;
  return candidate;
end $$;

-- Backfill anyone who signed up under v1.
update public.profiles set username = public.unique_username(display_name) where username is null;

alter table public.profiles
  alter column username set not null,
  add constraint username_format check (username ~ '^[A-Za-z0-9_]{3,20}$');
create unique index profiles_username_lower_idx on public.profiles (lower(username));

alter table public.profiles drop column display_name;

-- Is a username free? (Sign-up form checks before submitting.)
create or replace function public.username_available(name text)
returns boolean language sql stable security definer set search_path = public as $$
  select name ~ '^[A-Za-z0-9_]{3,20}$'
     and not exists (select 1 from public.profiles where lower(username) = lower(name))
$$;

-- ---------------------------------------------------------------------
-- Avatar catalogue
-- ---------------------------------------------------------------------
create type public.avatar_slot as enum ('model', 'color', 'addon', 'backdrop');
create type public.unlock_method as enum ('free', 'points', 'role');

create table public.avatar_items (
  id            text primary key,           -- matches the art id in the app
  slot          public.avatar_slot not null,
  name          text not null,
  era           text,                        -- "1890s", "100 AD" …
  description   text,
  unlock        public.unlock_method not null default 'points',
  cost_points   integer not null default 0 check (cost_points >= 0),
  required_role public.user_role,            -- for unlock = 'role'
  sort_order    integer not null default 0,
  is_active     boolean not null default true,
  check ((unlock = 'role') = (required_role is not null))
);

insert into public.avatar_items (id, slot, name, era, description, unlock, cost_points, required_role, sort_order) values
  -- Toilets (models)
  ('classic',      'model', 'The Classic',          'Today',   'Trusty porcelain. Never lets you down.',                 'free',     0, null,  0),
  ('outhouse',     'model', 'Holler Outhouse',      '1890s',   'Board-and-batten with the moon cut in the door.',        'points',  50, null, 10),
  ('chamber_pot',  'model', 'Chamber Pot',          '1700s',   'Under the bed, out of sight. Mostly.',                   'points',  75, null, 20),
  ('pull_chain',   'model', 'Victorian Pull-Chain', '1880s',   'High tank, brass chain, very proper.',                   'points', 100, null, 30),
  ('deco',         'model', 'Art Deco Deluxe',      '1920s',   'Gold trim for the Gatsby in you.',                       'points', 150, null, 40),
  ('roman',        'model', 'Roman Latrine',        '100 AD',  'Marble bench seating. Very social.',                     'points', 200, null, 50),
  ('space_age',    'model', 'Smart Throne 3000',    '2020s',   'Heated seat, buttons, opinions.',                        'points', 300, null, 60),
  ('golden',       'model', 'The Golden Throne',    'Legend',  'For those who have truly been everywhere.',              'points',1000, null, 70),
  -- Colours
  ('white',        'color', 'Porcelain White',      null,      null, 'free',    0, null,  0),
  ('sky',          'color', 'Sky Blue',             null,      null, 'free',    0, null,  1),
  ('pink',         'color', 'Bubblegum',            null,      null, 'free',    0, null,  2),
  ('mint',         'color', 'Mint',                 null,      null, 'free',    0, null,  3),
  ('avocado',      'color', 'Avocado',              '1970s',   'Straight out of a split-level.', 'points', 40, null, 10),
  ('harvest_gold', 'color', 'Harvest Gold',         '1970s',   null, 'points', 40, null, 11),
  ('seafoam',      'color', 'Seafoam',              '1950s',   null, 'points', 40, null, 12),
  ('midnight',     'color', 'Midnight',             null,      null, 'points', 60, null, 13),
  -- Add-ons
  ('none',         'addon', 'Nothing',              null,      null, 'free',    0, null,  0),
  ('plunger',      'addon', 'Trusty Plunger',       null,      'Always be prepared.', 'points', 30, null, 10),
  ('tp_tower',     'addon', 'TP Tower',             '2020',    'Stocked up.',          'points', 30, null, 11),
  ('rubber_duck',  'addon', 'Rubber Duck',          null,      'Moral support.',       'points', 40, null, 12),
  ('fuzzy_seat',   'addon', 'Fuzzy Seat Cover',     '1970s',   'Trusted contributors only.', 'role', 0, 'trusted',   20),
  ('hall_monitor', 'addon', 'Hall Pass Badge',      null,      'Moderators only.',           'role', 0, 'moderator', 21),
  ('crown',        'addon', 'Royal Flush Crown',    null,      'Admins only.',               'role', 0, 'admin',     22),
  -- Backdrops
  ('tile',         'backdrop', 'Subway Tile',       null,      null, 'free',    0, null,  0),
  ('night',        'backdrop', 'Midnight Run',      null,      null, 'free',    0, null,  1),
  ('truck_stop',   'backdrop', 'Truck Stop',        null,      'You know the one.',    'points', 60, null, 10),
  ('spa',          'backdrop', 'Day Spa',           null,      'Eucalyptus and calm.', 'points', 80, null, 11),
  ('wallpaper',    'backdrop', 'Grandma''s Wallpaper', '1960s', null,                   'points', 80, null, 12),
  ('carpeted',     'backdrop', 'Carpeted Bathroom', '1970s',   'Wall-to-wall shag. Moderators only.', 'role', 0, 'moderator', 20),
  ('throne_room',  'backdrop', 'Throne Room',       null,      'Admins only.',                        'role', 0, 'admin',     21);

alter table public.avatar_items enable row level security;
create policy "catalogue readable" on public.avatar_items for select using (true);

-- ---------------------------------------------------------------------
-- Player columns on profiles
-- ---------------------------------------------------------------------
alter table public.profiles
  add column avatar_model    text not null default 'classic' references public.avatar_items (id),
  add column avatar_color    text not null default 'white'   references public.avatar_items (id),
  add column avatar_addon    text not null default 'none'    references public.avatar_items (id),
  add column avatar_backdrop text not null default 'tile'    references public.avatar_items (id),
  add column points          integer not null default 0,     -- spendable balance
  add column lifetime_points integer not null default 0;     -- never goes down from spending

create index profiles_lifetime_points_idx on public.profiles (lifetime_points desc);

-- Items a player has bought with points.
create table public.user_unlocks (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  item_id     text not null references public.avatar_items (id),
  unlocked_at timestamptz not null default now(),
  primary key (user_id, item_id)
);

alter table public.user_unlocks enable row level security;
create policy "unlocks readable" on public.user_unlocks for select using (true);
-- No insert policy: unlocks only happen through unlock_avatar_item().

-- ---------------------------------------------------------------------
-- Points ledger
-- ---------------------------------------------------------------------
create table public.points_ledger (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  amount      integer not null,         -- +earned, -spent / clawed back
  reason      text not null,            -- 'bathroom' | 'review' | 'photo' | 'report' | 'unlock' | 'clawback' | 'grant'
  ref_id      text,                     -- what it was for
  note        text,
  created_at  timestamptz not null default now()
);

create index points_ledger_user_idx on public.points_ledger (user_id, created_at desc);
create index points_ledger_created_idx on public.points_ledger (created_at);
-- One award per thing, so deleting and re-posting can't farm points.
create unique index points_ledger_once_idx on public.points_ledger (user_id, reason, ref_id)
  where reason in ('bathroom', 'review', 'photo', 'report');

alter table public.points_ledger enable row level security;
create policy "own ledger" on public.points_ledger
  for select to authenticated using (user_id = auth.uid() or public.is_staff());

-- How many points each action earns.
create or replace function public.points_for(reason text)
returns integer language sql immutable as $$
  select case reason
    when 'bathroom' then 10
    when 'review'   then 5
    when 'photo'    then 5
    when 'report'   then 2   -- a report a moderator marks resolved
    else 0 end
$$;

-- Add (or remove) points. Earned points also count toward lifetime_points.
create or replace function public.award_points(
  p_user uuid, p_amount integer, p_reason text, p_ref text default null, p_note text default null)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if p_user is null or p_amount = 0 then return false; end if;
  begin
    insert into public.points_ledger (user_id, amount, reason, ref_id, note)
    values (p_user, p_amount, p_reason, p_ref, p_note);
  exception when unique_violation then
    return false;  -- already awarded for this
  end;
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles
     set points = points + p_amount,
         lifetime_points = greatest(0, lifetime_points + case when p_reason = 'unlock' then 0 else p_amount end)
   where id = p_user;
  perform set_config('gottago.system_write', 'off', true);
  return true;
end $$;

-- ---------------------------------------------------------------------
-- Earning: replace v1's contribution trigger so it also awards points
-- ---------------------------------------------------------------------
create or replace function public.bump_contribution()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  uid uuid;
  kind text;
  label text;
begin
  if tg_table_name = 'bathrooms' then
    uid := new.created_by; kind := 'bathroom'; label := 'Added ' || new.name;
  elsif tg_table_name = 'reviews' then
    uid := new.user_id; kind := 'review'; label := 'Reviewed a bathroom';
  else
    uid := new.user_id; kind := 'photo'; label := 'Added a photo';
  end if;
  if uid is null then return null; end if;

  -- Only first-time contributions count (re-posting after a delete doesn't).
  if public.award_points(uid, public.points_for(kind), kind, new.id::text, label) then
    perform set_config('gottago.system_write', 'on', true);
    update public.profiles
       set contribution_count = contribution_count + 1,
           role = case when role = 'user' and contribution_count + 1 >= 10
                       then 'trusted'::public.user_role else role end
     where id = uid;
    perform set_config('gottago.system_write', 'off', true);
  end if;
  return null;
end $$;

-- Deleting your own post takes its points back.
create or replace function public.clawback_points()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  uid uuid;
  kind text;
  earned integer;
begin
  if tg_table_name = 'bathrooms' then uid := old.created_by; kind := 'bathroom';
  elsif tg_table_name = 'reviews' then uid := old.user_id; kind := 'review';
  else uid := old.user_id; kind := 'photo';
  end if;
  -- Reviews/photos removed because their bathroom was deleted keep their points:
  -- only the post that was actually deleted is clawed back.
  if kind <> 'bathroom' then
    if not exists (select 1 from public.bathrooms where id = old.bathroom_id) then
      return null;
    end if;
  end if;
  if uid is null then return null; end if;
  select amount into earned from public.points_ledger
   where user_id = uid and reason = kind and ref_id = old.id::text;
  if earned is not null and earned > 0 then
    insert into public.points_ledger (user_id, amount, reason, ref_id, note)
    values (uid, -earned, 'clawback', old.id::text, 'Removed ' || kind);
    perform set_config('gottago.system_write', 'on', true);
    update public.profiles
       set points = points - earned,
           lifetime_points = greatest(0, lifetime_points - earned)
     where id = uid;
    perform set_config('gottago.system_write', 'off', true);
  end if;
  return null;
end $$;

create trigger bathrooms_clawback after delete on public.bathrooms
  for each row execute function public.clawback_points();
create trigger reviews_clawback after delete on public.reviews
  for each row execute function public.clawback_points();
create trigger photos_clawback after delete on public.photos
  for each row execute function public.clawback_points();

-- A report that a moderator marks resolved earns its reporter points.
create or replace function public.reward_report()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'resolved' and old.status is distinct from 'resolved' then
    perform public.award_points(new.reporter_id, public.points_for('report'), 'report',
                                new.id::text, 'Helpful report');
  end if;
  return null;
end $$;

create trigger reports_reward after update on public.reports
  for each row execute function public.reward_report();

-- ---------------------------------------------------------------------
-- Using items
-- ---------------------------------------------------------------------
create or replace function public.role_rank(r public.user_role)
returns integer language sql immutable as $$
  select case r when 'admin' then 4 when 'moderator' then 3 when 'trusted' then 2 else 1 end
$$;

-- Can this player put this item on their avatar?
create or replace function public.can_use_item(p_user uuid, p_item text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.avatar_items i
    left join public.profiles p on p.id = p_user
    where i.id = p_item and i.is_active and (
         i.unlock = 'free'
      or (i.unlock = 'role'   and public.role_rank(p.role) >= public.role_rank(i.required_role))
      or (i.unlock = 'points' and exists (select 1 from public.user_unlocks u
                                          where u.user_id = p_user and u.item_id = p_item))
    )
  )
$$;

-- Buy an item with points. Returns the new balance.
create or replace function public.unlock_avatar_item(p_item text)
returns integer language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  item public.avatar_items;
  balance integer;
begin
  if uid is null then raise exception 'Sign in first'; end if;
  select * into item from public.avatar_items where id = p_item and is_active;
  if item is null then raise exception 'No such item'; end if;
  if item.unlock = 'free' then raise exception 'That one is already free'; end if;
  if item.unlock = 'role' then raise exception 'That one comes with a role and can''t be bought'; end if;
  if exists (select 1 from public.user_unlocks where user_id = uid and item_id = p_item) then
    raise exception 'You already own that';
  end if;
  select points into balance from public.profiles where id = uid for update;
  if balance < item.cost_points then
    raise exception 'Not enough points (need %, have %)', item.cost_points, balance;
  end if;
  insert into public.user_unlocks (user_id, item_id) values (uid, p_item);
  perform public.award_points(uid, -item.cost_points, 'unlock', p_item, 'Unlocked ' || item.name);
  return balance - item.cost_points;
end $$;

-- Puts items a player can no longer use (e.g. after losing a role) back to defaults.
create or replace function public.sanitize_avatar(p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles p set
    avatar_model    = case when public.can_use_item(p.id, p.avatar_model)    then p.avatar_model    else 'classic' end,
    avatar_color    = case when public.can_use_item(p.id, p.avatar_color)    then p.avatar_color    else 'white'   end,
    avatar_addon    = case when public.can_use_item(p.id, p.avatar_addon)    then p.avatar_addon    else 'none'    end,
    avatar_backdrop = case when public.can_use_item(p.id, p.avatar_backdrop) then p.avatar_backdrop else 'tile'    end
  where p.id = p_user;
  perform set_config('gottago.system_write', 'off', true);
end $$;

-- Profile guard v2: players edit their own username and avatar (only with items
-- they can use, each in the right slot); points, roles and counts are system-only.
create or replace function public.guard_profile_update()
returns trigger language plpgsql as $$
begin
  if auth.uid() is null or public.in_system_write() then
    return new;
  end if;
  if not public.is_admin() then
    new.role := old.role;
    new.contribution_count := old.contribution_count;
  end if;
  new.points := old.points;
  new.lifetime_points := old.lifetime_points;

  if (new.avatar_model, new.avatar_color, new.avatar_addon, new.avatar_backdrop)
     is distinct from (old.avatar_model, old.avatar_color, old.avatar_addon, old.avatar_backdrop) then
    if not exists (select 1 from public.avatar_items where id = new.avatar_model and slot = 'model')
       or not exists (select 1 from public.avatar_items where id = new.avatar_color and slot = 'color')
       or not exists (select 1 from public.avatar_items where id = new.avatar_addon and slot = 'addon')
       or not exists (select 1 from public.avatar_items where id = new.avatar_backdrop and slot = 'backdrop') then
      raise exception 'That item doesn''t go in that slot';
    end if;
    if not (public.can_use_item(new.id, new.avatar_model) and public.can_use_item(new.id, new.avatar_color)
            and public.can_use_item(new.id, new.avatar_addon) and public.can_use_item(new.id, new.avatar_backdrop)) then
      raise exception 'You haven''t unlocked that item yet';
    end if;
  end if;
  return new;
end $$;

-- Admins changing roles also tidies up role-only items.
create or replace function public.set_user_role(target uuid, new_role public.user_role)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only';
  end if;
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles set role = new_role where id = target;
  perform set_config('gottago.system_write', 'off', true);
  perform public.sanitize_avatar(target);
end $$;

-- Admins can hand out points (contests, launch promos, apologies).
create or replace function public.grant_points(target uuid, amount integer, note text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Admins only'; end if;
  insert into public.points_ledger (user_id, amount, reason, note) values (target, amount, 'grant', note);
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles
     set points = points + amount,
         lifetime_points = greatest(0, lifetime_points + greatest(amount, 0))
   where id = target;
  perform set_config('gottago.system_write', 'off', true);
end $$;

-- ---------------------------------------------------------------------
-- New sign-ups get a username
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  wanted text := coalesce(
    nullif(new.raw_user_meta_data ->> 'username', ''),
    nullif(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'name', ''),
    split_part(coalesce(new.email, ''), '@', 1));
begin
  insert into public.profiles (id, username, avatar_url)
  values (new.id, public.unique_username(wanted), new.raw_user_meta_data ->> 'avatar_url')
  on conflict (id) do nothing;
  return new;
end $$;

-- ---------------------------------------------------------------------
-- Leaderboard
-- ---------------------------------------------------------------------
create or replace function public.leaderboard(period text default 'week', max_results integer default 50)
returns table (
  user_id uuid, username text, role public.user_role,
  avatar_model text, avatar_color text, avatar_addon text, avatar_backdrop text,
  points bigint, rank bigint)
language sql stable security definer set search_path = public as $$
  with earned as (
    select l.user_id, sum(l.amount) as pts
    from public.points_ledger l
    where l.reason <> 'unlock'
      and (period = 'all'
           or (period = 'week'  and l.created_at >= date_trunc('week', now()))
           or (period = 'month' and l.created_at >= date_trunc('month', now())))
    group by l.user_id
    having sum(l.amount) > 0
  )
  select p.id, p.username, p.role, p.avatar_model, p.avatar_color, p.avatar_addon, p.avatar_backdrop,
         e.pts, rank() over (order by e.pts desc)
  from earned e join public.profiles p on p.id = e.user_id
  order by e.pts desc, p.username
  limit least(max_results, 200)
$$;

-- ---------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------
grant select on public.avatar_items, public.user_unlocks, public.points_ledger to anon, authenticated;
grant execute on function public.leaderboard, public.username_available to anon, authenticated;
grant execute on function public.unlock_avatar_item, public.grant_points to authenticated;
revoke execute on function public.award_points, public.sanitize_avatar from anon, authenticated, public;
