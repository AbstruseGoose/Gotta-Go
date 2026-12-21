-- =====================================================================
-- GottaGo v3.6: what Google Play requires
--
--   * Block users: hide everything someone posts from your view.
--   * Terms of Use: record which version each player accepted.
--   * Delete my account: removes the account and everything tied to it.
--     Bathrooms they added stay on the map, no longer linked to them.
--     (The app deletes their photo files from storage first.)
--
-- Run after 20261225000000_app_config.sql.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Blocking
-- ---------------------------------------------------------------------
create table public.user_blocks (
  blocker_id  uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  blocked_id  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

alter table public.user_blocks enable row level security;
create policy "own blocks" on public.user_blocks
  for select to authenticated using (blocker_id = auth.uid());
create policy "block someone" on public.user_blocks
  for insert to authenticated with check (blocker_id = auth.uid());
create policy "unblock someone" on public.user_blocks
  for delete to authenticated using (blocker_id = auth.uid());
grant select, insert, delete on public.user_blocks to authenticated;

-- ---------------------------------------------------------------------
-- Terms of Use acceptance
-- ---------------------------------------------------------------------
alter table public.profiles
  add column if not exists terms_version integer not null default 0,
  add column if not exists terms_accepted_at timestamptz;

create or replace function public.accept_terms(p_version integer)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  perform set_config('gottago.system_write', 'on', true);
  update public.profiles
     set terms_version = greatest(terms_version, p_version), terms_accepted_at = now()
   where id = auth.uid();
  perform set_config('gottago.system_write', 'off', true);
end $$;

grant execute on function public.accept_terms to authenticated;

-- Players can't set these directly.
create or replace function public.guard_terms_columns()
returns trigger language plpgsql as $$
begin
  if auth.uid() is not null and not public.in_system_write() then
    new.terms_version := old.terms_version;
    new.terms_accepted_at := old.terms_accepted_at;
  end if;
  return new;
end $$;

create trigger profiles_guard_terms before update on public.profiles
  for each row execute function public.guard_terms_columns();

-- ---------------------------------------------------------------------
-- Delete my account
-- ---------------------------------------------------------------------
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public, auth as $$
declare
  me uuid := auth.uid();
begin
  if me is null then raise exception 'Sign in first'; end if;
  -- Bathrooms they added stay on the map, unlinked (created_by → null).
  -- Everything else of theirs (profile, reviews, photos rows, notes,
  -- check-ins, points, items, favourites, reports, blocks) goes with the
  -- profile through ON DELETE CASCADE.
  perform set_config('gottago.system_write', 'on', true);
  delete from auth.users where id = me;
  perform set_config('gottago.system_write', 'off', true);
end $$;

revoke execute on function public.delete_my_account from anon, public;
grant execute on function public.delete_my_account to authenticated;
