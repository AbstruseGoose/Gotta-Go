-- =====================================================================
-- GottaGo v3.1: accessory prices
--   Spare Rolls free; Paper Holder 15, Contour Mat 15, Plunger 10.
--   Everyone who already has an account had the holder, contour mat and
--   plunger before, so they keep them for free.
--   New accounts start with Spare Rolls, no mat and no plunger.
-- =====================================================================

update public.catalog_items set price = 0  where slot = 'paper'   and id = 'stack';
update public.catalog_items set price = 15 where slot = 'paper'   and id = 'holder';
update public.catalog_items set price = 15 where slot = 'mat'     and id = 'contour';
update public.catalog_items set price = 10 where slot = 'plunger' and id = 'classic';

update public.catalog_items set sort_order = 0 where slot = 'paper' and id = 'stack';
update public.catalog_items set sort_order = 1 where slot = 'paper' and id = 'holder';

insert into public.user_items (user_id, slot, item_id, source)
select p.id, x.slot, x.item_id, 'legacy'
  from public.profiles p
 cross join (values ('paper', 'holder'), ('mat', 'contour'), ('plunger', 'classic')) as x(slot, item_id)
on conflict do nothing;

alter table public.profiles alter column avatar set default
  '{"throne":"classic","throneColor":"mint","seat":"standard","seatColor":"white","floor":"plain","floorColor":"sky","floorAccent":"white","walls":"plain","wallColor":"lilac","trimColor":"white","wallArt":"gottago","paper":"stack","paperColor":"white","mat":"none","matColor":"grape","plunger":"none","plungerColor":"cherry","accessories":true,"extras":[]}'::jsonb;
