-- =====================================================================
-- GottaGo — remove the old Next.js prototype schema
-- DESTRUCTIVE: deletes the prototype's bathrooms, reviews, photos and
-- user_profiles rows. Auth accounts (auth.users) are NOT touched.
-- Run this once, then run migrations/20261217000000_init.sql.
-- =====================================================================

drop trigger if exists on_auth_user_created on auth.users;

drop table if exists public.photos        cascade;
drop table if exists public.reviews       cascade;
drop table if exists public.bathrooms     cascade;
drop table if exists public.user_profiles cascade;

drop function if exists public.handle_new_user()           cascade;
drop function if exists public.update_updated_at_column()  cascade;
drop function if exists public.update_bathroom_ratings()   cascade;
