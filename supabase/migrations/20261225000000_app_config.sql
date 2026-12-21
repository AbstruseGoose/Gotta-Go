-- =====================================================================
-- GottaGo v3.5: app settings the apps read at start
--
--   min_android_version  Android versions older than this must update
--                        before they can be used (e.g. after a database
--                        change old versions can't handle). Empty = none.
--   update_message       Optional extra line shown on the update banner.
--
-- "Is there a newer version?" itself comes from the latest GitHub release,
-- so publishing a release is all it takes to tell everyone.
-- Change values in Table Editor → app_config, or:
--   update public.app_config set value = '0.1.9' where key = 'min_android_version';
-- =====================================================================

create table public.app_config (
  key         text primary key,
  value       text not null default '',
  note        text,
  updated_at  timestamptz not null default now()
);

alter table public.app_config enable row level security;
create policy "anyone reads app settings" on public.app_config for select using (true);
create policy "admins change app settings" on public.app_config
  for all to authenticated using (public.is_admin()) with check (public.is_admin());
grant select on public.app_config to anon, authenticated;
grant insert, update, delete on public.app_config to authenticated;

insert into public.app_config (key, value, note) values
  ('min_android_version', '', 'Older Android versions must update first. Empty = no minimum.'),
  ('update_message', '', 'Extra line on the update banner. Empty = none.')
on conflict (key) do nothing;
