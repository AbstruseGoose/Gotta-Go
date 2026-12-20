-- =====================================================================
-- GottaGo v3.2: staff perks
--   * Admins own every shop item (they still earn points as usual).
--   * Moderators and admins earn points for bathrooms they place by hand
--     and for ratings made away from the bathroom.
-- =====================================================================

-- Is this user a moderator or admin? (For triggers, where the acting user
-- may not be the one being checked.)
create or replace function public.user_is_staff(p_user uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('moderator', 'admin') from public.profiles where id = p_user), false)
$$;

create or replace function public.user_is_admin(p_user uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'admin' from public.profiles where id = p_user), false)
$$;

-- Admins own everything; free items belong to everyone.
create or replace function public.owns_item(p_user uuid, p_slot text, p_id text)
returns boolean language sql stable security definer set search_path = public as $$
  select public.user_is_admin(p_user)
      or exists (select 1 from public.catalog_items i
                  where i.slot = p_slot and i.id = p_id and i.price = 0
                    and i.available_from is null and i.available_until is null)
      or exists (select 1 from public.user_items u
                  where u.user_id = p_user and u.slot = p_slot and u.item_id = p_id)
$$;

create or replace function public.points_on_bathroom()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  pending boolean := new.verified_at is null;
begin
  if new.created_by is null then return null; end if;
  if tg_op = 'INSERT' then
    -- On-site only: GPS pins count, hand-placed ones don't, except from
    -- moderators and admins.
    if new.location_source = 'gps' or public.user_is_staff(new.created_by) then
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

  -- On site: within about 150 m of the bathroom. Moderators and admins are
  -- exempt (they rate from reports, photos and remote checks).
  if not public.user_is_staff(new.user_id) then
    if new.rated_lat is null or new.rated_lng is null then return null; end if;
    if extensions.st_distance(b.location,
         extensions.st_setsrid(extensions.st_makepoint(new.rated_lng, new.rated_lat), 4326)::extensions.geography) > 150 then
      return null;
    end if;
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


revoke execute on function public.user_is_staff, public.user_is_admin from anon, public;
