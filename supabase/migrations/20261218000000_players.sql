-- =====================================================================
-- GottaGo — schema v2: players ("Flush Points" + Throne Builder)
--   * unique usernames
--   * Throne Builder avatar stored as JSON on the profile; the server
--     refuses any look that needs more points than the player has
--   * Flush Points: lifetime points (never spent) from point_events;
--     your total sets your rank, ranks unlock builder items
--   * new bathrooms' points stay pending until someone else rates them
--     or a moderator verifies them; 15 points a day max; on-site only
-- Run after 20261217000000_init.sql.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Usernames
-- ---------------------------------------------------------------------
alter table public.profiles add column username text;

create or replace function public.username_stem(raw text)
returns text language sql immutable as $$
  select left(coalesce(nullif(regexp_replace(coalesce(raw, ''), '[^A-Za-z0-9_]', '', 'g'), ''), 'Flusher'), 16)
$$;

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

update public.profiles set username = public.unique_username(display_name) where username is null;

alter table public.profiles
  alter column username set not null,
  add constraint username_format check (username ~ '^[A-Za-z0-9_]{3,20}$');
create unique index profiles_username_lower_idx on public.profiles (lower(username));
alter table public.profiles drop column display_name;

create or replace function public.username_available(name text)
returns boolean language sql stable security definer set search_path = public as $$
  select name ~ '^[A-Za-z0-9_]{3,20}$'
     and not exists (select 1 from public.profiles where lower(username) = lower(name))
$$;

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
-- Throne Builder catalogue
--   slot: throne | color | seat | floor | walls | art
--   An era throne brings its decor: any decor piece it names costs at
--   most the throne's price (throne_decor).
-- ---------------------------------------------------------------------
create table public.catalog_items (
  slot        text not null check (slot in ('throne', 'color', 'seat', 'floor', 'walls', 'art')),
  id          text not null,
  name        text not null,
  note        text,
  min_points  integer not null default 0 check (min_points >= 0),
  sort_order  integer not null default 0,
  primary key (slot, id)
);

insert into public.catalog_items (slot, id, name, note, min_points, sort_order) values
  ('throne', 'classic',   'Classic Flush',     'Today',   0,   0),
  ('throne', 'fifties',   'Starlight ''57',    '1950s',   40,  1),
  ('throne', 'victorian', 'Parlor Pull-Chain', '1890s',   50,  2),
  ('throne', 'seventies', 'Groovy ''74',       '1970s',   100, 3),
  ('throne', 'space',     'Orbit 3000',        'Future',  150, 4),
  ('color', 'white',     'Porcelain',    null, 0,   0),
  ('color', 'mint',      'Mint',         null, 0,   1),
  ('color', 'blush',     'Blush',        null, 0,   2),
  ('color', 'sky',       'Sky',          null, 0,   3),
  ('color', 'lilac',     'Lilac',        null, 0,   4),
  ('color', 'butter',    'Butter',       null, 5,   5),
  ('color', 'peach',     'Peach',        null, 5,   6),
  ('color', 'teal',      'Teal',         null, 25,  7),
  ('color', 'chrome',    'Chrome',       null, 25,  8),
  ('color', 'ivory',     'Ivory',        null, 25,  9),
  ('color', 'noir',      'Noir',         null, 25,  10),
  ('color', 'walnut',    'Walnut',       null, 30,  11),
  ('color', 'oak',       'Oak',          null, 30,  12),
  ('color', 'tangerine', 'Tangerine',    null, 30,  13),
  ('color', 'harvest',   'Harvest Gold', null, 30,  14),
  ('color', 'flamingo',  'Flamingo',     null, 50,  15),
  ('color', 'avocado',   'Avocado',      null, 50,  16),
  ('color', 'forest',    'Parlor Green', null, 50,  17),
  ('color', 'gold',      'Gold',         null, 100, 18),
  ('color', 'neon',      'Neon',         null, 100, 19),
  ('seat', 'standard', 'Standard Seat', 'Any colour',       0,   0),
  ('seat', 'wood',     'Oak Seat',      'Wood grain',       30,  1),
  ('seat', 'fuzzy',    'Fuzzy Cover',   'Plush lid + ring', 75,  2),
  ('seat', 'gilded',   'Gilded Seat',   'Sparkle finish',   150, 3),
  ('floor', 'plain',   'Plain',       'One colour',   0,   0),
  ('floor', 'checker', 'Checker',     'Two-tone',     10,  1),
  ('floor', 'planks',  'Wood Planks', 'Seams',        20,  2),
  ('floor', 'tiles',   'Big Tile',    'Grout lines',  25,  3),
  ('floor', 'diamond', 'Diamond',     'Two-tone',     35,  4),
  ('floor', 'carpet',  'Shag Carpet', 'Wall to wall', 75,  5),
  ('floor', 'grid',    'Neon Grid',   'Glow lines',   100, 6),
  ('walls', 'plain',    'Plain',         'One colour',   0,   0),
  ('walls', 'stripes',  'Stripes',       'Pinstripe',    10,  1),
  ('walls', 'dots',     'Dots',          'Wallpaper',    20,  2),
  ('walls', 'subway',   'Subway Tile',   'Full height',  25,  3),
  ('walls', 'paneling', 'Wood Paneling', 'Den style',    40,  4),
  ('walls', 'damask',   'Damask',        'Parlor paper', 50,  5),
  ('walls', 'metal',    'Hull Plates',   'Riveted',      100, 6),
  ('art', 'none',     'None',            'Bare wall',  0,   0),
  ('art', 'gottago',  'Gotta Go Sign',   'House sign', 0,   1),
  ('art', 'clock',    'Starburst Clock', '1950s',      40,  2),
  ('art', 'portrait', 'Portrait',        '1890s',      50,  3),
  ('art', 'sunburst', 'Sunburst Mirror', '1970s',      75,  4),
  ('art', 'porthole', 'Porthole',        'Future',     100, 5);

-- Decor that comes with each era throne. key = avatar field, value = item id.
create table public.throne_decor (
  throne_id text not null,
  key       text not null,
  value     text not null,
  primary key (throne_id, key)
);

insert into public.throne_decor (throne_id, key, value) values
  ('fifties', 'seat', 'standard'), ('fifties', 'seatColor', 'white'), ('fifties', 'floor', 'checker'),
  ('fifties', 'floorColor', 'white'), ('fifties', 'floorAccent', 'noir'), ('fifties', 'walls', 'subway'),
  ('fifties', 'wallColor', 'blush'), ('fifties', 'trimColor', 'noir'), ('fifties', 'wallArt', 'clock'),
  ('victorian', 'seat', 'wood'), ('victorian', 'seatColor', 'oak'), ('victorian', 'floor', 'checker'),
  ('victorian', 'floorColor', 'white'), ('victorian', 'floorAccent', 'noir'), ('victorian', 'walls', 'damask'),
  ('victorian', 'wallColor', 'forest'), ('victorian', 'trimColor', 'walnut'), ('victorian', 'wallArt', 'portrait'),
  ('seventies', 'seat', 'fuzzy'), ('seventies', 'seatColor', 'harvest'), ('seventies', 'floor', 'carpet'),
  ('seventies', 'floorColor', 'tangerine'), ('seventies', 'walls', 'paneling'), ('seventies', 'wallColor', 'walnut'),
  ('seventies', 'trimColor', 'harvest'), ('seventies', 'wallArt', 'sunburst'),
  ('space', 'seat', 'gilded'), ('space', 'seatColor', 'gold'), ('space', 'floor', 'grid'),
  ('space', 'floorColor', 'noir'), ('space', 'floorAccent', 'neon'), ('space', 'walls', 'metal'),
  ('space', 'wallColor', 'chrome'), ('space', 'trimColor', 'noir'), ('space', 'wallArt', 'porthole');

-- Each throne's own default colour (bundled at the throne's price too).
create table public.throne_colors (throne_id text primary key, color text not null);
insert into public.throne_colors values
  ('classic', 'white'), ('fifties', 'flamingo'), ('victorian', 'ivory'), ('seventies', 'avocado'), ('space', 'white');

alter table public.catalog_items enable row level security;
alter table public.throne_decor enable row level security;
alter table public.throne_colors enable row level security;
create policy "catalog readable" on public.catalog_items for select using (true);
create policy "decor readable" on public.throne_decor for select using (true);
create policy "throne colors readable" on public.throne_colors for select using (true);

-- Avatar field → catalogue slot.
create or replace function public.avatar_slot(key text)
returns text language sql immutable as $$
  select case key
    when 'throne' then 'throne' when 'seat' then 'seat' when 'floor' then 'floor'
    when 'walls' then 'walls' when 'wallArt' then 'art'
    when 'throneColor' then 'color' when 'seatColor' then 'color' when 'floorColor' then 'color'
    when 'floorAccent' then 'color' when 'wallColor' then 'color' when 'trimColor' then 'color'
  end
$$;

-- Points a whole look needs (the builder's `minPoints`). Null = invalid look.
create or replace function public.avatar_min_points(cfg jsonb)
returns integer language plpgsql stable set search_path = public as $$
declare
  throne text := cfg ->> 'throne';
  throne_cost integer;
  k text;
  v text;
  cost integer;
  needed integer := 0;
begin
  select min_points into throne_cost from public.catalog_items where slot = 'throne' and id = throne;
  if throne_cost is null then return null; end if;
  needed := throne_cost;
  foreach k in array array['seat', 'floor', 'walls', 'wallArt', 'throneColor', 'seatColor',
                           'floorColor', 'floorAccent', 'wallColor', 'trimColor'] loop
    v := cfg ->> k;
    if v is null then return null; end if;
    select min_points into cost from public.catalog_items where slot = public.avatar_slot(k) and id = v;
    if cost is null then return null; end if;
    -- The floor's pattern colour only matters for patterned floors.
    if k = 'floorAccent' and (cfg ->> 'floor') in ('plain', 'carpet') then
      cost := 0;
    end if;
    if exists (select 1 from public.throne_decor d where d.throne_id = throne and d.key = k and d.value = v)
       or (k = 'throneColor' and exists (select 1 from public.throne_colors t where t.throne_id = throne and t.color = v)) then
      cost := least(cost, throne_cost);
    end if;
    needed := greatest(needed, cost);
  end loop;
  return needed;
end $$;

-- ---------------------------------------------------------------------
-- Player columns
-- ---------------------------------------------------------------------
alter table public.profiles
  add column avatar jsonb not null default
    '{"throne":"classic","throneColor":"mint","seat":"standard","seatColor":"white","floor":"plain","floorColor":"sky","floorAccent":"white","walls":"plain","wallColor":"lilac","trimColor":"white","wallArt":"gottago","accessories":true}'::jsonb,
  add column points_total integer not null default 0;

create index profiles_points_idx on public.profiles (points_total desc);

-- Where the reviewer was when rating (on-site check). Sent by the app.
alter table public.reviews
  add column rated_lat double precision,
  add column rated_lng double precision;

-- Moderator verification confirms an add's pending points.
alter table public.bathrooms add column verified_at timestamptz;

-- Only moderators set verified_at (through verify_bathroom).
create or replace function public.guard_bathroom_verified()
returns trigger language plpgsql as $$
begin
  if auth.uid() is not null and not public.in_system_write() and not public.is_staff() then
    if tg_op = 'INSERT' then
      new.verified_at := null;
    else
      new.verified_at := old.verified_at;
    end if;
  end if;
  return new;
end $$;

create trigger bathrooms_guard_verified before insert or update on public.bathrooms
  for each row execute function public.guard_bathroom_verified();

-- ---------------------------------------------------------------------
-- Flush Points ledger
-- ---------------------------------------------------------------------
create table public.point_events (
  id           bigint generated always as identity primary key,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  kind         text not null check (kind in (
                 'rate', 'add', 'add_photo', 'add_details',
                 'fresh_check', 'first_flush', 'status_report', 'helpful', 'streak', 'grant')),
  bathroom_id  uuid references public.bathrooms (id) on delete set null,
  ref_id       text,
  points       integer not null,
  status       text not null default 'confirmed' check (status in ('pending', 'confirmed', 'revoked')),
  note         text,
  created_at   timestamptz not null default now(),
  confirmed_at timestamptz
);

create index point_events_user_idx on public.point_events (user_id, created_at desc);
create index point_events_bathroom_idx on public.point_events (bathroom_id);
create index point_events_created_idx on public.point_events (created_at);
-- Each add bonus once per bathroom.
create unique index point_events_add_once on public.point_events (user_id, kind, bathroom_id)
  where kind in ('add', 'add_photo', 'add_details', 'first_flush');

alter table public.point_events enable row level security;
create policy "own events" on public.point_events
  for select to authenticated using (user_id = auth.uid() or public.is_staff());

create or replace function public.refresh_points_total(p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles set points_total = coalesce((
    select sum(points) from public.point_events where user_id = p_user and status = 'confirmed'), 0)
  where id = p_user;
  perform set_config('gottago.system_write', 'off', true);
end $$;

create or replace function public.on_point_event()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.refresh_points_total(coalesce(new.user_id, old.user_id));
  return null;
end $$;

create trigger point_events_total after insert or update or delete on public.point_events
  for each row execute function public.on_point_event();

-- Award points, respecting the 15-a-day cap (pending counts toward it).
-- Returns the points actually awarded (0 = nothing recorded).
create or replace function public.award(
  p_user uuid, p_kind text, p_points integer, p_bathroom uuid, p_ref text,
  p_note text, p_pending boolean default false)
returns integer language plpgsql security definer set search_path = public as $$
declare
  today integer;
  give integer;
begin
  if p_user is null or p_points <= 0 then return 0; end if;
  if p_kind <> 'grant' then
    select coalesce(sum(points), 0) into today from public.point_events
     where user_id = p_user and status <> 'revoked' and kind <> 'grant'
       and created_at >= date_trunc('day', now());
    give := least(p_points, greatest(0, 15 - today));
  else
    give := p_points;
  end if;
  if give <= 0 then return 0; end if;
  begin
    insert into public.point_events (user_id, kind, bathroom_id, ref_id, points, status, note, confirmed_at)
    values (p_user, p_kind, p_bathroom, p_ref, give,
            case when p_pending then 'pending' else 'confirmed' end, p_note,
            case when p_pending then null else now() end);
  exception when unique_violation then
    return 0;
  end;
  return give;
end $$;

-- Confirms an add's pending points.
create or replace function public.confirm_add(p_bathroom uuid)
returns void language sql security definer set search_path = public as $$
  update public.point_events set status = 'confirmed', confirmed_at = now()
   where bathroom_id = p_bathroom and status = 'pending'
     and kind in ('add', 'add_photo', 'add_details');
$$;

-- Takes back points for a removed or fake post.
create or replace function public.revoke_points(p_ref text, p_bathroom uuid default null)
returns void language sql security definer set search_path = public as $$
  update public.point_events set status = 'revoked'
   where status <> 'revoked'
     and (ref_id = p_ref or (p_bathroom is not null and bathroom_id = p_bathroom
                             and kind in ('add', 'add_photo', 'add_details')));
$$;

-- ---------------------------------------------------------------------
-- Earning: adding bathrooms (+1, +1 photo, +1 details), pending
-- ---------------------------------------------------------------------
create or replace function public.has_details(b public.bathrooms)
returns boolean language sql immutable as $$
  select char_length(coalesce(b.description, '')) >= 10 and (b.open_24h or char_length(coalesce(b.hours, '')) > 0)
$$;

create or replace function public.points_on_bathroom()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  pending boolean := new.verified_at is null;
begin
  if new.created_by is null then return null; end if;
  if tg_op = 'INSERT' then
    -- On-site only: GPS pins count, hand-placed ones don't.
    if new.location_source = 'gps' then
      perform public.award(new.created_by, 'add', 1, new.id, new.id::text, 'Added ' || new.name, pending);
    end if;
  end if;
  if public.has_details(new) and exists (
       select 1 from public.point_events where user_id = new.created_by and kind = 'add'
         and bathroom_id = new.id and status <> 'revoked') then
    perform public.award(new.created_by, 'add_details', 1, new.id, new.id::text,
                         'Details for ' || new.name, pending);
  end if;
  if tg_op = 'UPDATE' and new.verified_at is not null and old.verified_at is null then
    perform public.confirm_add(new.id);
  end if;
  return null;
end $$;

create trigger bathrooms_points after insert or update on public.bathrooms
  for each row execute function public.points_on_bathroom();

create or replace function public.points_on_photo()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  b public.bathrooms;
begin
  select * into b from public.bathrooms where id = new.bathroom_id;
  if b.created_by = new.user_id and exists (
       select 1 from public.point_events where user_id = new.user_id and kind = 'add'
         and bathroom_id = b.id and status <> 'revoked') then
    perform public.award(new.user_id, 'add_photo', 1, b.id, b.id::text,
                         'Photo for ' || b.name, b.verified_at is null and exists (
                           select 1 from public.point_events where bathroom_id = b.id
                             and kind = 'add' and status = 'pending'));
  end if;
  return null;
end $$;

create trigger photos_points after insert on public.photos
  for each row execute function public.points_on_photo();

-- ---------------------------------------------------------------------
-- Earning: rating (+1, detailed +2) and its bonuses
-- ---------------------------------------------------------------------
create or replace function public.points_on_review()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  b public.bathrooms;
  detailed boolean;
  sub_ratings integer;
  prior_last timestamptz;
  got integer;
  weeks integer;
begin
  if new.is_hidden then return null; end if;
  if tg_op = 'UPDATE' then
    if (new.overall, new.cleanliness, new.smell, new.safety, new.supplies,
        new.accessibility, new.crowding, new.comment)
       is not distinct from (old.overall, old.cleanliness, old.smell, old.safety, old.supplies,
        old.accessibility, old.crowding, old.comment) then
      return null;
    end if;
  end if;
  select * into b from public.bathrooms where id = new.bathroom_id;

  -- On site: within about 150 m of the bathroom.
  if new.rated_lat is null or new.rated_lng is null then return null; end if;
  if extensions.st_distance(b.location,
       extensions.st_setsrid(extensions.st_makepoint(new.rated_lng, new.rated_lat), 4326)::extensions.geography) > 150 then
    return null;
  end if;

  -- One earning rating per bathroom per 30 days.
  if exists (select 1 from public.point_events where user_id = new.user_id and kind = 'rate'
               and bathroom_id = b.id and status <> 'revoked'
               and created_at > now() - interval '30 days') then
    return null;
  end if;

  -- When anyone else last rated it (before this rating).
  select max(r.updated_at) into prior_last from public.reviews r
   where r.bathroom_id = b.id and r.id <> new.id;

  sub_ratings := num_nonnulls(new.cleanliness, new.smell, new.safety, new.supplies, new.accessibility, new.crowding);
  detailed := sub_ratings >= 3 or char_length(coalesce(new.comment, '')) >= 20;
  got := public.award(new.user_id, 'rate', case when detailed then 2 else 1 end, b.id, new.id::text,
                      case when detailed then 'Detailed rating' else 'Rated' end || ' · ' || b.name);
  if got = 0 then return null; end if;

  -- Fresh Check: nobody had rated it in 30+ days.
  if (prior_last is not null and prior_last < now() - interval '30 days')
     or (prior_last is null and b.created_at < now() - interval '30 days') then
    perform public.award(new.user_id, 'fresh_check', 1, b.id, new.id::text, 'Fresh Check · ' || b.name);
  end if;

  -- First Flush: first to rate someone else's new add; that also confirms the add.
  if b.created_by is not null and b.created_by <> new.user_id then
    if not exists (select 1 from public.point_events where kind = 'first_flush' and bathroom_id = b.id) then
      perform public.award(new.user_id, 'first_flush', 1, b.id, new.id::text, 'First Flush · ' || b.name);
    end if;
    perform public.confirm_add(b.id);
  end if;

  -- Weekly Streak: rated in each of the last 4 weeks (this one included).
  select count(distinct date_trunc('week', created_at)) into weeks from public.point_events
   where user_id = new.user_id and kind = 'rate' and status <> 'revoked'
     and created_at >= date_trunc('week', now()) - interval '3 weeks';
  if weeks >= 4 and not exists (select 1 from public.point_events where user_id = new.user_id
                                  and kind = 'streak' and created_at > now() - interval '28 days') then
    perform public.award(new.user_id, 'streak', 3, null, null, '4-week streak');
  end if;
  return null;
end $$;

create trigger reviews_points after insert or update on public.reviews
  for each row execute function public.points_on_review();

-- ---------------------------------------------------------------------
-- Helpful votes (+1 to the author at 3 votes, at most 5 a week)
-- ---------------------------------------------------------------------
create table public.review_votes (
  review_id  uuid not null references public.reviews (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  created_at timestamptz not null default now(),
  primary key (review_id, user_id)
);

alter table public.review_votes enable row level security;
create policy "votes readable" on public.review_votes for select using (true);
create policy "vote as yourself" on public.review_votes
  for insert to authenticated with check (user_id = auth.uid()
    and not exists (select 1 from public.reviews r where r.id = review_id and r.user_id = auth.uid()));
create policy "unvote" on public.review_votes
  for delete to authenticated using (user_id = auth.uid());

alter table public.reviews add column helpful_count integer not null default 0;

create or replace function public.on_vote()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  rid uuid := coalesce(new.review_id, old.review_id);
  r public.reviews;
  n integer;
begin
  select count(*) into n from public.review_votes where review_id = rid;
  perform set_config('gottago.system_write', 'on', true);
  update public.reviews set helpful_count = n where id = rid returning * into r;
  perform set_config('gottago.system_write', 'off', true);
  if r.id is null then return null; end if;
  if tg_op = 'INSERT' and n >= 3
     and not exists (select 1 from public.point_events where kind = 'helpful' and ref_id = rid::text)
     and (select count(*) from public.point_events where user_id = r.user_id and kind = 'helpful'
            and created_at > now() - interval '7 days') < 5 then
    perform public.award(r.user_id, 'helpful', 1, r.bathroom_id, rid::text, 'Review marked helpful');
  end if;
  return null;
end $$;

create trigger review_votes_count after insert or delete on public.review_votes
  for each row execute function public.on_vote();

-- Keep helpful_count system-only.
create or replace function public.guard_review_helpful()
returns trigger language plpgsql as $$
begin
  if auth.uid() is not null and not public.in_system_write() then
    new.helpful_count := old.helpful_count;
  end if;
  return new;
end $$;

create trigger reviews_guard_helpful before update on public.reviews
  for each row execute function public.guard_review_helpful();

-- ---------------------------------------------------------------------
-- Status Report: a report a moderator confirms (+1)
-- ---------------------------------------------------------------------
create or replace function public.reward_report()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'resolved' and old.status is distinct from 'resolved' then
    perform public.award(new.reporter_id, 'status_report', 1, new.bathroom_id, new.id::text, 'Status report confirmed');
  end if;
  return null;
end $$;

create trigger reports_reward after update on public.reports
  for each row execute function public.reward_report();

-- ---------------------------------------------------------------------
-- Taking points back: deleted / hidden posts
-- ---------------------------------------------------------------------
create or replace function public.revoke_on_delete()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_table_name = 'bathrooms' then
    perform public.revoke_points(old.id::text, old.id);
  elsif tg_table_name = 'reviews' then
    -- Reviews removed because their bathroom was deleted keep their points.
    if exists (select 1 from public.bathrooms where id = old.bathroom_id) then
      perform public.revoke_points(old.id::text);
    end if;
  end if;
  return null;
end $$;

create trigger bathrooms_revoke after delete on public.bathrooms
  for each row execute function public.revoke_on_delete();
create trigger reviews_revoke after delete on public.reviews
  for each row execute function public.revoke_on_delete();

create or replace function public.revoke_on_hide()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.is_hidden and not old.is_hidden then
    perform public.revoke_points(new.id::text);
  end if;
  return null;
end $$;

create trigger reviews_revoke_hidden after update on public.reviews
  for each row execute function public.revoke_on_hide();

-- ---------------------------------------------------------------------
-- Profile guard v2: points are system-only; avatar must be affordable
-- ---------------------------------------------------------------------
create or replace function public.guard_profile_update()
returns trigger language plpgsql as $$
declare
  needed integer;
begin
  if auth.uid() is null or public.in_system_write() then
    return new;
  end if;
  if not public.is_admin() then
    new.role := old.role;
    new.contribution_count := old.contribution_count;
  end if;
  new.points_total := old.points_total;
  if new.avatar is distinct from old.avatar then
    needed := public.avatar_min_points(new.avatar);
    if needed is null then
      raise exception 'That avatar has an item that doesn''t exist';
    end if;
    if needed > old.points_total then
      raise exception 'That look needs % points (you have %)', needed, old.points_total;
    end if;
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------------
-- Staff tools
-- ---------------------------------------------------------------------
create or replace function public.verify_bathroom(p_bathroom uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_staff() then raise exception 'Only moderators can verify'; end if;
  perform set_config('gottago.system_write', 'on', true);
  update public.bathrooms set verified_at = now() where id = p_bathroom and verified_at is null;
  perform set_config('gottago.system_write', 'off', true);
  perform public.confirm_add(p_bathroom);
end $$;

create or replace function public.grant_points(target uuid, amount integer, note text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Admins only'; end if;
  if amount = 0 then return; end if;
  if amount > 0 then
    perform public.award(target, 'grant', amount, null, null, coalesce(note, 'Bonus'));
  else
    insert into public.point_events (user_id, kind, points, note, confirmed_at)
    values (target, 'grant', amount, coalesce(note, 'Adjustment'), now());
  end if;
end $$;

-- ---------------------------------------------------------------------
-- Leaderboard (confirmed points earned in the period)
-- ---------------------------------------------------------------------
create or replace function public.leaderboard(period text default 'week', max_results integer default 50)
returns table (user_id uuid, username text, role public.user_role, avatar jsonb,
               points bigint, points_total integer, rank bigint)
language sql stable security definer set search_path = public as $$
  with earned as (
    select e.user_id, sum(e.points) as pts
    from public.point_events e
    where e.status = 'confirmed'
      and (period = 'all'
           or (period = 'week'  and e.created_at >= date_trunc('week', now()))
           or (period = 'month' and e.created_at >= date_trunc('month', now())))
    group by e.user_id
    having sum(e.points) > 0
  )
  select p.id, p.username, p.role, p.avatar, e.pts, p.points_total, rank() over (order by e.pts desc)
  from earned e join public.profiles p on p.id = e.user_id
  order by e.pts desc, p.username
  limit least(max_results, 200)
$$;

-- ---------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------
grant select on public.catalog_items, public.throne_decor, public.throne_colors,
  public.point_events, public.review_votes to anon, authenticated;
grant insert, delete on public.review_votes to authenticated;
grant execute on function public.leaderboard, public.username_available, public.avatar_min_points
  to anon, authenticated;
grant execute on function public.verify_bathroom, public.grant_points to authenticated;
revoke execute on function public.award, public.confirm_add, public.revoke_points,
  public.refresh_points_total from anon, authenticated, public;
