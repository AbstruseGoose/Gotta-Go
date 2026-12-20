-- =====================================================================
-- GottaGo v3: Flush Points wallet + Throne Shop
--
--   * Points are a wallet now: earn them, save up, spend them in the shop.
--     Items you buy are yours for good.
--   * Earned points land right away (no more "pending until someone
--     rates it"). A moderator removing a fake post takes them back, even
--     if that leaves the wallet below zero.
--   * Ranks stay, as status: they follow lifetime EARNED points, so
--     spending never lowers your rank. More ranks were added.
--   * Seasonal drops: limited-time accessories ("extras") with a sale
--     window, art served from a URL so a new drop needs no app update.
--   * Ready for buying points with real money later (point_purchases +
--     credit_points, callable only from the server with the service key).
--
-- Run after 20261218000000_players.sql. Safe to run once on live data.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Wallet columns
--   points_total   = lifetime earned (ranks, leaderboard)  — unchanged name
--   points_balance = spendable wallet (earned + bought − spent)
-- ---------------------------------------------------------------------
alter table public.profiles add column if not exists points_balance integer not null default 0;

alter table public.point_events drop constraint if exists point_events_kind_check;
alter table public.point_events add constraint point_events_kind_check check (kind in (
  'rate', 'add', 'add_photo', 'add_details',
  'fresh_check', 'first_flush', 'status_report', 'helpful', 'streak', 'grant',
  'spend',     -- shop purchase (negative)
  'bought',    -- points bought with real money (later)
  'refund'));  -- shop purchase undone by an admin

-- Kinds that are not "earning" (left out of rank, leaderboard and daily cap).
create or replace function public.is_earning(kind text)
returns boolean language sql immutable as $$
  select kind not in ('spend', 'bought', 'refund')
$$;

create or replace function public.refresh_points_total(p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles p set
    points_total = coalesce((select sum(points) from public.point_events
                              where user_id = p_user and status = 'confirmed' and public.is_earning(kind)), 0),
    points_balance = coalesce((select sum(points) from public.point_events
                                where user_id = p_user and status = 'confirmed'), 0)
  where p.id = p_user;
  perform set_config('gottago.system_write', 'off', true);
end $$;

-- Earned points land right away now; p_pending is ignored (kept so the
-- v2 triggers keep working). The 15-a-day cap counts earning only.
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
     where user_id = p_user and status <> 'revoked' and kind <> 'grant' and public.is_earning(kind)
       and created_at >= date_trunc('day', now());
    give := least(p_points, greatest(0, 15 - today));
  else
    give := p_points;
  end if;
  if give <= 0 then return 0; end if;
  begin
    insert into public.point_events (user_id, kind, bathroom_id, ref_id, points, status, note, confirmed_at)
    values (p_user, p_kind, p_bathroom, p_ref, give, 'confirmed', p_note, now());
  exception when unique_violation then
    return 0;
  end;
  return give;
end $$;

-- Anything still waiting from v2 counts now.
update public.point_events set status = 'confirmed', confirmed_at = coalesce(confirmed_at, now())
 where status = 'pending';

-- ---------------------------------------------------------------------
-- Shop catalogue
--   price           what it costs (v2's min_points carried over)
--   available_from/ sale window; null = always on sale. Out of the
--   available_until window it can't be bought, but owners keep it.
--   season          label for drops ("Winter 2026")
--   layer, art_url  extras only: drawn behind the throne ('back') or in
--                   front of everything ('front'), full-size 480×450 PNG,
--                   or an animated GIF/WebP that loops.
-- ---------------------------------------------------------------------
alter table public.catalog_items drop constraint if exists catalog_items_slot_check;
alter table public.catalog_items add constraint catalog_items_slot_check
  check (slot in ('throne', 'color', 'seat', 'floor', 'walls', 'art', 'paper', 'mat', 'plunger', 'extra'));

alter table public.catalog_items
  add column if not exists price integer,
  add column if not exists available_from timestamptz,
  add column if not exists available_until timestamptz,
  add column if not exists season text,
  add column if not exists layer text check (layer in ('back', 'front')),
  add column if not exists art_url text,
  add column if not exists created_at timestamptz not null default now();

update public.catalog_items set price = min_points where price is null;
alter table public.catalog_items alter column price set not null;
alter table public.catalog_items alter column price set default 0;
alter table public.catalog_items add constraint catalog_items_price_check check (price >= 0);
alter table public.catalog_items add constraint catalog_items_extra_art
  check (slot <> 'extra' or (layer is not null and art_url is not null));

-- Accessories, split up: each has its own style and colour.
insert into public.catalog_items (slot, id, name, note, price, sort_order) values
  ('paper',   'holder',  'Paper Holder',    'Roll on a stand',    0,  0),
  ('paper',   'stack',   'Spare Rolls',     'A little pyramid',   15, 1),
  ('paper',   'none',    'No Paper',        'Living dangerously', 0,  9),
  ('mat',     'contour', 'Contour Mat',     'Hugs the base',      0,  0),
  ('mat',     'round',   'Round Rug',       'Soft and simple',    15, 1),
  ('mat',     'shag',    'Shag Mat',        'Deep pile',          30, 2),
  ('mat',     'none',    'No Mat',          'Bare floor',         0,  9),
  ('plunger', 'classic', 'Plunger',         'The classic',        0,  0),
  ('plunger', 'bellows', 'Bellows Plunger', 'Heavy duty',         20, 1),
  ('plunger', 'none',    'No Plunger',      'Feeling lucky',      0,  9),
  ('color',   'grape',   'Grape',           null,                 0,  20),
  ('color',   'cherry',  'Cherry',          null,                 0,  21)
on conflict (slot, id) do nothing;

-- Avatar field → catalogue slot, now with the accessories.
create or replace function public.avatar_slot(key text)
returns text language sql immutable as $$
  select case key
    when 'throne' then 'throne' when 'seat' then 'seat' when 'floor' then 'floor'
    when 'walls' then 'walls' when 'wallArt' then 'art'
    when 'paper' then 'paper' when 'mat' then 'mat' when 'plunger' then 'plunger'
    when 'throneColor' then 'color' when 'seatColor' then 'color' when 'floorColor' then 'color'
    when 'floorAccent' then 'color' when 'wallColor' then 'color' when 'trimColor' then 'color'
    when 'paperColor' then 'color' when 'matColor' then 'color' when 'plungerColor' then 'color'
  end
$$;

create or replace function public.on_sale(i public.catalog_items)
returns boolean language sql stable as $$
  select (i.available_from is null or i.available_from <= now())
     and (i.available_until is null or i.available_until > now())
$$;

-- First seasonal drop. Art lives on the GottaGo website.
insert into public.catalog_items
  (slot, id, name, note, min_points, price, sort_order, season, layer, art_url, available_from, available_until)
values
  ('extra', 'w26_lights', 'String Lights', 'Twinkling along the walls', 0, 30, 100, 'Winter 2026', 'back',
   'https://abstrusegoose.github.io/Gotta-Go/shop/winter-2026/lights.gif',
   '2026-12-19 00:00-05', '2027-01-07 00:00-05'),
  ('extra', 'w26_snow', 'Snow Day', 'Snow falling in your room', 0, 40, 101, 'Winter 2026', 'front',
   'https://abstrusegoose.github.io/Gotta-Go/shop/winter-2026/snow.gif',
   '2026-12-19 00:00-05', '2027-01-07 00:00-05'),
  ('extra', 'w26_tree', 'Little Tree', 'A tree in the corner', 0, 60, 102, 'Winter 2026', 'back',
   'https://abstrusegoose.github.io/Gotta-Go/shop/winter-2026/tree.png',
   '2026-12-19 00:00-05', '2027-01-07 00:00-05'),
  ('extra', 'w26_gifts', 'Gift Pile', 'Wrapped and ready', 0, 50, 103, 'Winter 2026', 'front',
   'https://abstrusegoose.github.io/Gotta-Go/shop/winter-2026/gifts.png',
   '2026-12-19 00:00-05', '2027-01-07 00:00-05')
on conflict (slot, id) do nothing;

-- Shop art bucket (public read, admins upload) for future drops.
insert into storage.buckets (id, name, public)
values ('shop-art', 'shop-art', true)
on conflict (id) do nothing;

create policy "shop art readable" on storage.objects
  for select using (bucket_id = 'shop-art');
create policy "admins upload shop art" on storage.objects
  for insert to authenticated with check (bucket_id = 'shop-art' and public.is_admin());
create policy "admins change shop art" on storage.objects
  for update to authenticated using (bucket_id = 'shop-art' and public.is_admin());
create policy "admins remove shop art" on storage.objects
  for delete to authenticated using (bucket_id = 'shop-art' and public.is_admin());

-- Admins manage the catalogue (drops) from the app or the dashboard.
create policy "admins manage catalog" on public.catalog_items
  for all to authenticated using (public.is_admin()) with check (public.is_admin());
grant insert, update, delete on public.catalog_items to authenticated;

-- ---------------------------------------------------------------------
-- What each player owns
-- ---------------------------------------------------------------------
create table if not exists public.user_items (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  slot        text not null,
  item_id     text not null,
  source      text not null default 'purchase' check (source in ('purchase', 'bundle', 'grant', 'legacy')),
  price_paid  integer not null default 0,
  acquired_at timestamptz not null default now(),
  primary key (user_id, slot, item_id),
  foreign key (slot, item_id) references public.catalog_items (slot, id) on update cascade
);

alter table public.user_items enable row level security;
create policy "own items" on public.user_items
  for select to authenticated using (user_id = auth.uid() or public.is_staff());
grant select on public.user_items to authenticated;

-- Free items (price 0, no sale window) belong to everyone.
create or replace function public.owns_item(p_user uuid, p_slot text, p_id text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.catalog_items i
                  where i.slot = p_slot and i.id = p_id and i.price = 0
                    and i.available_from is null and i.available_until is null)
      or exists (select 1 from public.user_items u
                  where u.user_id = p_user and u.slot = p_slot and u.item_id = p_id)
$$;

-- Keep everyone's current look: what they're wearing now is theirs.
insert into public.user_items (user_id, slot, item_id, source)
select p.id, public.avatar_slot(k), p.avatar ->> k, 'legacy'
  from public.profiles p
 cross join unnest(array['throne', 'seat', 'floor', 'walls', 'wallArt', 'throneColor', 'seatColor',
                         'floorColor', 'floorAccent', 'wallColor', 'trimColor']) k
 where exists (select 1 from public.catalog_items i
                where i.slot = public.avatar_slot(k) and i.id = p.avatar ->> k and i.price > 0)
on conflict do nothing;

-- ---------------------------------------------------------------------
-- Buying
--   buy_items(['throne:fifties', 'color:gold', 'extra:w26_tree'])
--   All or nothing. A throne brings its matching decor and colour.
--   Returns the new wallet balance.
-- ---------------------------------------------------------------------
create or replace function public.buy_items(p_items text[])
returns integer language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  entry text;
  s text;
  v text;
  item public.catalog_items;
  wanted public.catalog_items[] := '{}';
  total integer := 0;
  balance integer;
  bundle text[] := '{}';
begin
  if me is null then raise exception 'Sign in to shop'; end if;
  if coalesce(array_length(p_items, 1), 0) = 0 then
    select points_balance into balance from public.profiles where id = me;
    return balance;
  end if;
  if array_length(p_items, 1) > 30 then raise exception 'Too many items at once'; end if;

  -- Lock the wallet row so two purchases can't overspend.
  select points_balance into balance from public.profiles where id = me for update;

  -- Thrones first: their decor comes free with them.
  foreach entry in array p_items loop
    s := split_part(entry, ':', 1);
    v := split_part(entry, ':', 2);
    if s = 'throne' then
      bundle := bundle || array(
        select public.avatar_slot(d.key) || ':' || d.value from public.throne_decor d where d.throne_id = v
        union all
        select 'color:' || t.color from public.throne_colors t where t.throne_id = v);
    end if;
  end loop;

  foreach entry in array p_items loop
    s := split_part(entry, ':', 1);
    v := split_part(entry, ':', 2);
    select * into item from public.catalog_items where slot = s and id = v;
    if not found then raise exception 'There''s no item called %', entry; end if;
    if public.owns_item(me, s, v) or entry = any(bundle) then continue; end if;
    if exists (select 1 from unnest(wanted) w where w.slot = s and w.id = v) then continue; end if;
    if not public.on_sale(item) then raise exception '% isn''t on sale any more', item.name; end if;
    wanted := wanted || item;
    total := total + item.price;
  end loop;

  if total > balance then
    raise exception 'That costs % points (you have %)', total, balance;
  end if;

  foreach item in array wanted loop
    insert into public.user_items (user_id, slot, item_id, source, price_paid)
    values (me, item.slot, item.id, 'purchase', item.price);
    if item.price > 0 then
      insert into public.point_events (user_id, kind, ref_id, points, status, note, confirmed_at)
      values (me, 'spend', item.slot || ':' || item.id, -item.price, 'confirmed', 'Bought ' || item.name, now());
    end if;
    if item.slot = 'throne' then
      insert into public.user_items (user_id, slot, item_id, source)
      select me, public.avatar_slot(d.key), d.value, 'bundle'
        from public.throne_decor d where d.throne_id = item.id
      union
      select me, 'color', t.color, 'bundle' from public.throne_colors t where t.throne_id = item.id
      on conflict do nothing;
    end if;
  end loop;

  select points_balance into balance from public.profiles where id = me;
  return balance;
end $$;

-- Admin: give an item for free (prizes, support).
create or replace function public.grant_item(target uuid, p_slot text, p_id text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Admins only'; end if;
  insert into public.user_items (user_id, slot, item_id, source)
  values (target, p_slot, p_id, 'grant') on conflict do nothing;
end $$;

-- ---------------------------------------------------------------------
-- Avatar check v3: every piece must be owned; up to 3 extras.
-- Returns null when the look is fine, otherwise what's wrong.
-- ---------------------------------------------------------------------
create or replace function public.avatar_problem(p_user uuid, cfg jsonb)
returns text language plpgsql stable security definer set search_path = public as $$
declare
  k text;
  v text;
  s text;
  nm text;
begin
  foreach k in array array['throne', 'seat', 'floor', 'walls', 'wallArt', 'throneColor', 'seatColor',
                           'floorColor', 'floorAccent', 'wallColor', 'trimColor'] loop
    v := cfg ->> k;
    s := public.avatar_slot(k);
    if v is null or not exists (select 1 from public.catalog_items where slot = s and id = v) then
      return 'That avatar has an item that doesn''t exist';
    end if;
    -- The pattern colour only shows on patterned floors.
    if k = 'floorAccent' and (cfg ->> 'floor') in ('plain', 'carpet') then continue; end if;
    if not public.owns_item(p_user, s, v) then
      select name into nm from public.catalog_items where slot = s and id = v;
      return 'You don''t own ' || nm || ' yet';
    end if;
  end loop;
  -- Accessories (optional: looks saved before the split don't have them).
  foreach k in array array['paper', 'mat', 'plunger', 'paperColor', 'matColor', 'plungerColor'] loop
    v := cfg ->> k;
    if v is null then continue; end if;
    -- A colour for an accessory that's switched off doesn't count.
    if k like '%Color' and (cfg ->> replace(k, 'Color', '')) = 'none' then continue; end if;
    s := public.avatar_slot(k);
    if not exists (select 1 from public.catalog_items where slot = s and id = v) then
      return 'That avatar has an item that doesn''t exist';
    end if;
    if not public.owns_item(p_user, s, v) then
      select name into nm from public.catalog_items where slot = s and id = v;
      return 'You don''t own ' || nm || ' yet';
    end if;
  end loop;
  if cfg ? 'extras' then
    if jsonb_typeof(cfg -> 'extras') <> 'array' or jsonb_array_length(cfg -> 'extras') > 3 then
      return 'Up to 3 extras at a time';
    end if;
    for v in select jsonb_array_elements_text(cfg -> 'extras') loop
      if not public.owns_item(p_user, 'extra', v) then
        return 'You don''t own that extra yet';
      end if;
    end loop;
  end if;
  return null;
end $$;

create or replace function public.guard_profile_update()
returns trigger language plpgsql as $$
declare
  problem text;
begin
  if auth.uid() is null or public.in_system_write() then
    return new;
  end if;
  if not public.is_admin() then
    new.role := old.role;
    new.contribution_count := old.contribution_count;
  end if;
  new.points_total := old.points_total;
  new.points_balance := old.points_balance;
  if new.avatar is distinct from old.avatar then
    problem := public.avatar_problem(new.id, new.avatar);
    if problem is not null then raise exception '%', problem; end if;
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------------
-- Real money, later. A payment webhook (Stripe / Google Play Billing),
-- running server-side with the service key, calls credit_points once per
-- receipt. Players can't call it.
-- ---------------------------------------------------------------------
create table if not exists public.point_purchases (
  id            bigint generated always as identity primary key,
  user_id       uuid not null references public.profiles (id) on delete cascade,
  provider      text not null check (provider in ('stripe', 'google_play', 'apple', 'manual')),
  provider_ref  text not null,
  product_id    text,
  points        integer not null check (points > 0),
  amount_cents  integer,
  currency      text,
  status        text not null default 'credited' check (status in ('credited', 'refunded')),
  created_at    timestamptz not null default now(),
  unique (provider, provider_ref)
);

alter table public.point_purchases enable row level security;
create policy "own purchases" on public.point_purchases
  for select to authenticated using (user_id = auth.uid() or public.is_admin());
grant select on public.point_purchases to authenticated;

create or replace function public.credit_points(
  p_user uuid, p_points integer, p_provider text, p_ref text,
  p_product text default null, p_amount_cents integer default null, p_currency text default null)
returns integer language plpgsql security definer set search_path = public as $$
declare
  pid bigint;
begin
  insert into public.point_purchases (user_id, provider, provider_ref, product_id, points, amount_cents, currency)
  values (p_user, p_provider, p_ref, p_product, p_points, p_amount_cents, p_currency)
  on conflict (provider, provider_ref) do nothing
  returning id into pid;
  if pid is null then return 0; end if;  -- receipt already credited
  insert into public.point_events (user_id, kind, ref_id, points, status, note, confirmed_at)
  values (p_user, 'bought', p_provider || ':' || p_ref, p_points, 'confirmed', 'Bought ' || p_points || ' points', now());
  return p_points;
end $$;

-- ---------------------------------------------------------------------
-- Leaderboard counts earned points only
-- ---------------------------------------------------------------------
create or replace function public.leaderboard(period text default 'week', max_results integer default 50)
returns table (user_id uuid, username text, role public.user_role, avatar jsonb,
               points bigint, points_total integer, rank bigint)
language sql stable security definer set search_path = public as $$
  with earned as (
    select e.user_id, sum(e.points) as pts
    from public.point_events e
    where e.status = 'confirmed' and public.is_earning(e.kind)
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
-- Recount every wallet from the ledger
-- ---------------------------------------------------------------------
do $$
declare r record;
begin
  for r in select id from public.profiles loop
    perform public.refresh_points_total(r.id);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------
grant execute on function public.buy_items, public.avatar_problem to authenticated;
grant execute on function public.grant_item to authenticated;
grant execute on function public.on_sale, public.is_earning to anon, authenticated;
revoke execute on function public.credit_points, public.owns_item from anon, authenticated, public;
