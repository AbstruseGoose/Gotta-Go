-- =====================================================================
-- GottaGo — database schema v1
-- Run once on a clean Supabase project (SQL Editor → paste → Run),
-- or with the Supabase CLI:  supabase db push
--
-- If the project still has the old Next.js prototype tables, run
-- supabase/reset_legacy.sql FIRST.
-- =====================================================================

create extension if not exists postgis with schema extensions;

-- ---------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------
create type public.user_role as enum ('user', 'trusted', 'moderator', 'admin');

create type public.place_type as enum (
  'business', 'restaurant', 'gas_station', 'store', 'park',
  'public_building', 'transit', 'rest_area', 'portable', 'other'
);

create type public.access_type as enum (
  'public',          -- walk in
  'customers_only',  -- buy something first
  'ask_for_key',     -- ask staff for a key / token
  'code'             -- door code
);

create type public.bathroom_status as enum ('active', 'pending', 'hidden', 'closed');

create type public.report_reason as enum (
  'closed', 'wrong_location', 'wrong_info', 'duplicate', 'inappropriate', 'unsafe', 'other'
);

create type public.report_status as enum ('open', 'resolved', 'dismissed');

-- ---------------------------------------------------------------------
-- Shared helpers
-- ---------------------------------------------------------------------
-- Triggers that maintain derived data (rating averages, contribution counts)
-- set this flag so the "guard" triggers below let their writes through.
create or replace function public.in_system_write()
returns boolean language sql stable as $$
  select coalesce(current_setting('gottago.system_write', true), '') = 'on'
$$;

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- ---------------------------------------------------------------------
-- Profiles (one per auth user; no email or personal data stored here)
-- ---------------------------------------------------------------------
create table public.profiles (
  id                 uuid primary key references auth.users (id) on delete cascade,
  display_name       text check (char_length(display_name) between 1 and 40),
  avatar_url         text,
  role               public.user_role not null default 'user',
  contribution_count integer not null default 0,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();

-- Role checks. SECURITY DEFINER so RLS policies can call them without recursion.
create or replace function public.current_role_rank()
returns integer language sql stable security definer set search_path = public as $$
  select case p.role
           when 'admin' then 4 when 'moderator' then 3 when 'trusted' then 2 else 1 end
  from public.profiles p where p.id = auth.uid()
$$;

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(public.current_role_rank() >= 3, false)
$$;

create or replace function public.is_trusted()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(public.current_role_rank() >= 2, false)
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(public.current_role_rank() >= 4, false)
$$;

-- Auto-create a profile when someone signs up.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name, avatar_url)
  values (
    new.id,
    left(coalesce(
      nullif(new.raw_user_meta_data ->> 'display_name', ''),
      nullif(new.raw_user_meta_data ->> 'full_name', ''),
      nullif(new.raw_user_meta_data ->> 'name', ''),
      'Anonymous'), 40),
    new.raw_user_meta_data ->> 'avatar_url'
  )
  on conflict (id) do nothing;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Regular users can't promote themselves or pad their counts.
create or replace function public.guard_profile_update()
returns trigger language plpgsql as $$
begin
  if auth.uid() is not null and not public.is_admin() and not public.in_system_write() then
    new.role := old.role;
    new.contribution_count := old.contribution_count;
  end if;
  return new;
end $$;

create trigger profiles_guard before update on public.profiles
  for each row execute function public.guard_profile_update();

-- ---------------------------------------------------------------------
-- Bathrooms
-- ---------------------------------------------------------------------
create table public.bathrooms (
  id                 uuid primary key default gen_random_uuid(),
  name               text not null check (char_length(name) between 2 and 80),
  description        text check (char_length(description) <= 1000),  -- where it is inside, tips
  address            text check (char_length(address) <= 200),

  latitude           double precision not null check (latitude between -90 and 90),
  longitude          double precision not null check (longitude between -180 and 180),
  location           extensions.geography(point, 4326)
                       generated always as (
                         extensions.st_setsrid(extensions.st_makepoint(longitude, latitude), 4326)::extensions.geography
                       ) stored,
  location_source    text not null default 'gps' check (location_source in ('gps', 'manual')),

  place_type         public.place_type not null default 'other',
  access             public.access_type not null default 'public',
  access_code        text check (char_length(access_code) <= 40),
  is_free            boolean not null default true,
  open_24h           boolean not null default false,
  hours              text check (char_length(hours) <= 200),

  -- Amenities
  wheelchair_accessible boolean not null default false,
  changing_table        boolean not null default false,
  gender_neutral        boolean not null default false,
  family_room           boolean not null default false,
  single_stall          boolean not null default false,
  menstrual_products    boolean not null default false,
  shower                boolean not null default false,

  -- Rating aggregates (maintained by trigger from reviews; 1–5 scale)
  review_count       integer not null default 0,
  avg_overall        numeric(3,2),
  avg_cleanliness    numeric(3,2),
  avg_smell          numeric(3,2),
  avg_safety         numeric(3,2),
  avg_supplies       numeric(3,2),
  avg_accessibility  numeric(3,2),
  avg_crowding       numeric(3,2),   -- 5 = never crowded
  last_reviewed_at   timestamptz,

  status             public.bathroom_status not null default 'active',
  created_by         uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

create index bathrooms_location_idx on public.bathrooms using gist (location);
create index bathrooms_status_idx   on public.bathrooms (status);
create index bathrooms_created_by_idx on public.bathrooms (created_by);

create trigger bathrooms_updated_at before update on public.bathrooms
  for each row execute function public.set_updated_at();

-- Only trusted+ may place a pin by hand or move one; only staff may change status;
-- rating aggregates are never client-writable.
create or replace function public.guard_bathroom_write()
returns trigger language plpgsql as $$
begin
  if auth.uid() is null or public.in_system_write() then
    return new;  -- service role / SQL editor / internal aggregate refresh
  end if;

  if tg_op = 'INSERT' then
    new.created_by := auth.uid();
    if new.location_source = 'manual' and not public.is_trusted() then
      raise exception 'Only trusted contributors can place pins manually';
    end if;
    if not public.is_staff() then
      new.status := 'active';
    end if;
    new.review_count := 0;
    new.avg_overall := null; new.avg_cleanliness := null; new.avg_smell := null;
    new.avg_safety := null; new.avg_supplies := null; new.avg_accessibility := null;
    new.avg_crowding := null; new.last_reviewed_at := null;
  else
    if (new.latitude, new.longitude) is distinct from (old.latitude, old.longitude)
       and not public.is_trusted() then
      raise exception 'Only trusted contributors can move a pin';
    end if;
    if new.status is distinct from old.status and not public.is_staff() then
      raise exception 'Only moderators can change a bathroom''s status';
    end if;
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    new.review_count := old.review_count;
    new.avg_overall := old.avg_overall; new.avg_cleanliness := old.avg_cleanliness;
    new.avg_smell := old.avg_smell; new.avg_safety := old.avg_safety;
    new.avg_supplies := old.avg_supplies; new.avg_accessibility := old.avg_accessibility;
    new.avg_crowding := old.avg_crowding; new.last_reviewed_at := old.last_reviewed_at;
  end if;
  return new;
end $$;

create trigger bathrooms_guard before insert or update on public.bathrooms
  for each row execute function public.guard_bathroom_write();

-- ---------------------------------------------------------------------
-- Reviews (1–5 per category; overall required, the rest optional)
-- ---------------------------------------------------------------------
create table public.reviews (
  id             uuid primary key default gen_random_uuid(),
  bathroom_id    uuid not null references public.bathrooms (id) on delete cascade,
  user_id        uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  overall        smallint not null check (overall between 1 and 5),
  cleanliness    smallint check (cleanliness between 1 and 5),
  smell          smallint check (smell between 1 and 5),
  safety         smallint check (safety between 1 and 5),
  supplies       smallint check (supplies between 1 and 5),
  accessibility  smallint check (accessibility between 1 and 5),
  crowding       smallint check (crowding between 1 and 5),
  comment        text check (char_length(comment) <= 1000),
  is_hidden      boolean not null default false,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (bathroom_id, user_id)
);

create index reviews_bathroom_idx on public.reviews (bathroom_id, created_at desc);
create index reviews_user_idx on public.reviews (user_id);

create trigger reviews_updated_at before update on public.reviews
  for each row execute function public.set_updated_at();

create or replace function public.guard_review_write()
returns trigger language plpgsql as $$
begin
  if auth.uid() is null then return new; end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.is_hidden := false;
  elsif not public.is_staff() then
    new.is_hidden := old.is_hidden;
    new.user_id := old.user_id;
    new.bathroom_id := old.bathroom_id;
  end if;
  return new;
end $$;

create trigger reviews_guard before insert or update on public.reviews
  for each row execute function public.guard_review_write();

-- Recompute a bathroom's averages from its visible reviews.
create or replace function public.refresh_bathroom_ratings(p_bathroom uuid)
returns void language sql security definer set search_path = public as $$
  update public.bathrooms b set
    review_count      = s.n,
    avg_overall       = s.overall,
    avg_cleanliness   = s.cleanliness,
    avg_smell         = s.smell,
    avg_safety        = s.safety,
    avg_supplies      = s.supplies,
    avg_accessibility = s.accessibility,
    avg_crowding      = s.crowding,
    last_reviewed_at  = s.last_at
  from (
    select count(*)::int                   as n,
           round(avg(overall), 2)          as overall,
           round(avg(cleanliness), 2)      as cleanliness,
           round(avg(smell), 2)            as smell,
           round(avg(safety), 2)           as safety,
           round(avg(supplies), 2)         as supplies,
           round(avg(accessibility), 2)    as accessibility,
           round(avg(crowding), 2)         as crowding,
           max(created_at)                 as last_at
    from public.reviews
    where bathroom_id = p_bathroom and not is_hidden
  ) s
  where b.id = p_bathroom;
$$;

create or replace function public.on_review_change()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform set_config('gottago.system_write', 'on', true);
  if tg_op in ('UPDATE', 'DELETE') then
    perform public.refresh_bathroom_ratings(old.bathroom_id);
  end if;
  if tg_op in ('INSERT', 'UPDATE') then
    perform public.refresh_bathroom_ratings(new.bathroom_id);
  end if;
  perform set_config('gottago.system_write', 'off', true);
  return null;
end $$;

create trigger reviews_refresh_ratings
  after insert or update or delete on public.reviews
  for each row execute function public.on_review_change();

-- ---------------------------------------------------------------------
-- Photos (files live in Storage bucket "bathroom-photos")
-- ---------------------------------------------------------------------
create table public.photos (
  id            uuid primary key default gen_random_uuid(),
  bathroom_id   uuid not null references public.bathrooms (id) on delete cascade,
  user_id       uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  storage_path  text not null unique,   -- "<user_id>/<bathroom_id>/<file>.jpg"
  caption       text check (char_length(caption) <= 200),
  is_hidden     boolean not null default false,
  created_at    timestamptz not null default now()
);

create index photos_bathroom_idx on public.photos (bathroom_id, created_at desc);

create or replace function public.guard_photo_write()
returns trigger language plpgsql as $$
begin
  if auth.uid() is null then return new; end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.is_hidden := false;
    if split_part(new.storage_path, '/', 1) <> auth.uid()::text then
      raise exception 'Photo path must start with your user id';
    end if;
  elsif not public.is_staff() then
    raise exception 'Only moderators can edit photos';
  end if;
  return new;
end $$;

create trigger photos_guard before insert or update on public.photos
  for each row execute function public.guard_photo_write();

-- ---------------------------------------------------------------------
-- Reports (flag a bathroom, review or photo for moderators)
-- ---------------------------------------------------------------------
create table public.reports (
  id           uuid primary key default gen_random_uuid(),
  reporter_id  uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  bathroom_id  uuid references public.bathrooms (id) on delete cascade,
  review_id    uuid references public.reviews (id) on delete cascade,
  photo_id     uuid references public.photos (id) on delete cascade,
  reason       public.report_reason not null,
  details      text check (char_length(details) <= 1000),
  status       public.report_status not null default 'open',
  resolved_by  uuid references public.profiles (id) on delete set null,
  resolved_at  timestamptz,
  created_at   timestamptz not null default now(),
  check (num_nonnulls(bathroom_id, review_id, photo_id) >= 1)
);

create index reports_status_idx on public.reports (status, created_at desc);

create or replace function public.guard_report_write()
returns trigger language plpgsql as $$
begin
  if auth.uid() is null then return new; end if;
  if tg_op = 'INSERT' then
    new.reporter_id := auth.uid();
    new.status := 'open';
    new.resolved_by := null;
    new.resolved_at := null;
  else
    if new.status is distinct from old.status and new.status <> 'open' then
      new.resolved_by := auth.uid();
      new.resolved_at := now();
    end if;
  end if;
  return new;
end $$;

create trigger reports_guard before insert or update on public.reports
  for each row execute function public.guard_report_write();

-- ---------------------------------------------------------------------
-- Favorites
-- ---------------------------------------------------------------------
create table public.favorites (
  user_id      uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  bathroom_id  uuid not null references public.bathrooms (id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (user_id, bathroom_id)
);

-- ---------------------------------------------------------------------
-- Contribution counting + auto-promotion to "trusted"
-- (10 contributions = bathrooms added + reviews + photos)
-- ---------------------------------------------------------------------
create or replace function public.bump_contribution()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  uid uuid;
begin
  if tg_table_name = 'bathrooms' then uid := new.created_by; else uid := new.user_id; end if;
  if uid is null then return null; end if;
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles
     set contribution_count = contribution_count + 1,
         role = case when role = 'user' and contribution_count + 1 >= 10
                     then 'trusted'::public.user_role else role end
   where id = uid;
  perform set_config('gottago.system_write', 'off', true);
  return null;
end $$;

create trigger bathrooms_contribution after insert on public.bathrooms
  for each row execute function public.bump_contribution();
create trigger reviews_contribution after insert on public.reviews
  for each row execute function public.bump_contribution();
create trigger photos_contribution after insert on public.photos
  for each row execute function public.bump_contribution();

-- ---------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------
alter table public.profiles  enable row level security;
alter table public.bathrooms enable row level security;
alter table public.reviews   enable row level security;
alter table public.photos    enable row level security;
alter table public.reports   enable row level security;
alter table public.favorites enable row level security;

-- profiles
create policy "profiles readable by all" on public.profiles
  for select using (true);
create policy "update own profile" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy "admins update any profile" on public.profiles
  for update to authenticated using (public.is_admin());

-- bathrooms
create policy "active bathrooms readable" on public.bathrooms
  for select using (status in ('active', 'closed') or created_by = auth.uid() or public.is_staff());
create policy "signed-in users add bathrooms" on public.bathrooms
  for insert to authenticated with check (true);
create policy "creator or trusted edit bathrooms" on public.bathrooms
  for update to authenticated
  using (created_by = auth.uid() or public.is_trusted())
  with check (created_by = auth.uid() or public.is_trusted());
create policy "staff delete bathrooms" on public.bathrooms
  for delete to authenticated using (public.is_staff());

-- reviews
create policy "visible reviews readable" on public.reviews
  for select using (not is_hidden or user_id = auth.uid() or public.is_staff());
create policy "signed-in users review" on public.reviews
  for insert to authenticated with check (true);
create policy "edit own review or staff" on public.reviews
  for update to authenticated using (user_id = auth.uid() or public.is_staff());
create policy "delete own review or staff" on public.reviews
  for delete to authenticated using (user_id = auth.uid() or public.is_staff());

-- photos
create policy "visible photos readable" on public.photos
  for select using (not is_hidden or user_id = auth.uid() or public.is_staff());
create policy "signed-in users add photos" on public.photos
  for insert to authenticated with check (true);
create policy "staff edit photos" on public.photos
  for update to authenticated using (public.is_staff());
create policy "delete own photo or staff" on public.photos
  for delete to authenticated using (user_id = auth.uid() or public.is_staff());

-- reports
create policy "reporter or staff read reports" on public.reports
  for select to authenticated using (reporter_id = auth.uid() or public.is_staff());
create policy "signed-in users report" on public.reports
  for insert to authenticated with check (true);
create policy "staff resolve reports" on public.reports
  for update to authenticated using (public.is_staff());

-- favorites
create policy "own favorites" on public.favorites
  for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------------------------------------------------------------------
-- Queries the app calls (RPC)
-- ---------------------------------------------------------------------

-- Bathrooms near a point, closest first. Distance in meters.
create or replace function public.nearby_bathrooms(
  lat double precision,
  lng double precision,
  radius_m double precision default 8000,
  max_results integer default 200
)
returns table (bathroom public.bathrooms, distance_m double precision)
language sql stable set search_path = public, extensions as $$
  select b, st_distance(b.location, st_setsrid(st_makepoint(lng, lat), 4326)::geography)
  from public.bathrooms b
  where st_dwithin(b.location, st_setsrid(st_makepoint(lng, lat), 4326)::geography,
                   least(radius_m, 100000))
    and b.status in ('active', 'closed')
  order by b.location <-> st_setsrid(st_makepoint(lng, lat), 4326)::geography
  limit least(max_results, 500)
$$;

-- Bathrooms inside the visible map rectangle.
create or replace function public.bathrooms_in_view(
  min_lat double precision, min_lng double precision,
  max_lat double precision, max_lng double precision,
  max_results integer default 300
)
returns setof public.bathrooms
language sql stable set search_path = public, extensions as $$
  select b.*
  from public.bathrooms b
  where b.location && st_makeenvelope(min_lng, min_lat, max_lng, max_lat, 4326)::geography
    and b.status in ('active', 'closed')
  order by b.avg_overall desc nulls last
  limit least(max_results, 1000)
$$;

-- Possible duplicates within 40 m — shown before someone adds a new pin.
create or replace function public.possible_duplicates(lat double precision, lng double precision)
returns setof public.bathrooms
language sql stable set search_path = public, extensions as $$
  select b.* from public.bathrooms b
  where st_dwithin(b.location, st_setsrid(st_makepoint(lng, lat), 4326)::geography, 40)
    and b.status <> 'hidden'
  order by b.location <-> st_setsrid(st_makepoint(lng, lat), 4326)::geography
  limit 5
$$;

-- Admins change roles.
create or replace function public.set_user_role(target uuid, new_role public.user_role)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only';
  end if;
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles set role = new_role where id = target;
  perform set_config('gottago.system_write', 'off', true);
end $$;

-- ---------------------------------------------------------------------
-- Storage: public-read photo bucket; users upload into their own folder
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('bathroom-photos', 'bathroom-photos', true)
on conflict (id) do nothing;

create policy "photo files readable" on storage.objects
  for select using (bucket_id = 'bathroom-photos');
create policy "upload to own photo folder" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'bathroom-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delete own photo files or staff" on storage.objects
  for delete to authenticated
  using (bucket_id = 'bathroom-photos'
         and ((storage.foldername(name))[1] = auth.uid()::text or public.is_staff()));

-- ---------------------------------------------------------------------
-- Grants (Supabase exposes the public schema through these roles)
-- ---------------------------------------------------------------------
grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to anon, authenticated;
grant insert, update, delete on all tables in schema public to authenticated;
grant execute on function public.nearby_bathrooms, public.bathrooms_in_view,
  public.possible_duplicates to anon, authenticated;
grant execute on function public.set_user_role to authenticated;
