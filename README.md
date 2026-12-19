# GottaGo

Community-powered bathroom finder. Find a clean bathroom fast, see how it rates on
cleanliness, smell, safety, supplies, accessibility and crowding, and add the ones
you find.

One Flutter codebase builds the **Android app** and the **website**. Data lives in
**Supabase** (Postgres + PostGIS, Auth, Storage).

## What's in v1

- Map of bathrooms in view (colour-coded pins by rating) with a synced list
- Sort by closest, overall, cleanest, smell, safest, best stocked, most accessible,
  least crowded or most reviewed. Filter by free, accessible, changing table,
  gender neutral, open 24h, or 4★ and up
- Bathroom page: photos, ratings breakdown, access (walk-in, customers only, ask for
  key, door code), hours, amenities, directions, and reviews
- Add a bathroom from your GPS, with a check for duplicates within 40 m
- Reviews: 1–5 stars, where only "overall" is required. One review per person per
  bathroom, and you can edit it
- Photo uploads from the camera or gallery
- Favorites
- Report a bathroom, review or photo; moderators work a report queue
- Roles: **user → trusted** (automatic at 10 contributions; can place pins by hand
  and move pins) **→ moderator → admin** (admins change roles in the app)

### Players (v2): Throne Builder + Flush Points

- **Usernames**: unique, 3–20 letters/numbers/_, chosen at sign-up.
- **Avatars**: each player builds a 16-bit isometric bathroom around their throne
  (Throne Builder: throne, seat, floor, walls, extras, 20 colours). The room, or a
  close-up of the throne at small sizes, shows next to their username on every
  review, photo and bathroom they add. Layers live in `assets/throne/`; the
  catalogue is in `lib/avatar/throne.dart` and mirrored in `catalog_items` /
  `throne_decor` in the database.
  - Era thrones: Starlight '57 (40), Parlor Pull-Chain (50), Groovy '74 (100),
    Orbit 3000 (150). Picking one brings its matching decor at the throne's price.
  - The database refuses to save a look that needs more points than the player has.
- **Flush Points** (lifetime, never spent): rate +1 (detailed +2); add a bathroom +1,
  +1 with a photo, +1 with details. Bonuses: Fresh Check, First Flush, Status Report,
  Helpful (3 helpful votes), Weekly Streak (+3). Guardrails: one rating per bathroom
  per 30 days, only within ~150 m, a new bathroom's points stay pending until someone
  else rates it or a moderator verifies it, 15 points a day max, points revoked when
  a post is removed or hidden.
- **Ranks**: Rookie 0 · Regular 10 · Inspector 25 · Connoisseur 50 · Royal Flush 100 ·
  Throne Legend 150.
- **Leaderboard**: week / month / all time, by confirmed points.

### Look

Pixel style from the Throne Builder design, in two modes: **Porcelain** (light) and
**Onyx** (dark), or **Auto** to follow the phone. Switch from the app bar or
My account → Look. Fonts: Press Start 2P and Pixelify Sans (SIL OFL, bundled in
`assets/fonts`).

Browsing needs no account. Adding, reviewing and uploading need an email sign-in.

## Repo layout

```
lib/
  main.dart                 app entry, routes, theme
  config.dart               Supabase URL/key, map tiles (override with --dart-define)
  models.dart               Bathroom, Review, Photo, Profile, Report + enums
  data/repository.dart      every database / storage call
  state/app_state.dart      signed-in user, role, favorites, GPS
  screens/                  home (map+list), bathroom, edit, review, auth, profile, admin
  widgets/common.dart       pins, stars, rating bars, tiles
supabase/
  migrations/20261217000000_init.sql   the whole schema (tables, RLS, triggers, RPCs, storage)
  reset_legacy.sql                     drops the old Next.js prototype tables
android/app/gottago-beta.jks           shared key for sideloaded beta APKs (see Signing)
.github/workflows/build.yml            analyze → test → APK + web → artifacts / release / Pages
```

The old Next.js prototype is still on the `main` branch history if you need it.

## 1. Set up the database (once)

In the Supabase dashboard for the project, open **SQL Editor**:

1. If the old prototype tables are there, run `supabase/reset_legacy.sql`.
   **It deletes the prototype's bathrooms/reviews/photos.** Auth accounts are kept.
2. Run `supabase/migrations/20261217000000_init.sql`, then
   `supabase/migrations/20261218000000_players.sql`.
3. **Authentication → Providers → Email**: on. Leave "Confirm email" on.
4. **Authentication → URL Configuration → Site URL**: your web address (e.g.
   `https://abstrusegoose.github.io/Gotta-Go/`). Confirmation emails link there.
5. Sign up in the app, then make yourself admin:

   ```sql
   update public.profiles set role = 'admin'
   where id = (select id from auth.users where email = 'you@example.com');
   ```

What the database enforces (not just the app):
- Anyone can read active bathrooms, visible reviews and photos. Only signed-in
  users can write.
- People can't promote themselves, pad their contribution counts, or write the
  rating averages. Averages are recomputed by trigger, and hidden reviews don't count.
- Only trusted+ can place or move pins by hand. Only moderators can hide, close
  or delete bathrooms or hide reviews and photos.
- Photos upload to `bathroom-photos/<your user id>/…`, and you can only write
  into your own folder.
- Points and avatar unlocks are enforced in the database too: players can't edit
  their points, verify their own bathrooms, or save a look they haven't earned.
- RPCs used by the app: `bathrooms_in_view`, `nearby_bathrooms`,
  `possible_duplicates`, `set_user_role`, `leaderboard`, `username_available`,
  `verify_bathroom`, `grant_points`, `avatar_min_points`.

New schema changes go in new files under `supabase/migrations/` (timestamped). Don't
edit the init file once it has been applied.

## 2. Get the Android app (no Play Store needed)

Every push builds an APK in GitHub Actions:

- **Actions → build → latest run → Artifacts → `GottaGo-apk`** (you must be signed in
  to GitHub), or
- **To share a download link:** tag a release (`git tag v0.1.0 && git push --tags`).
  The APK is attached to a GitHub Release (marked pre-release) that anyone with the
  link can download.

To install on a phone, open the APK and allow "Install unknown apps" for the browser
or file manager when Android asks. Every build has a higher version code and the same
signature, so new APKs install over old ones and keep sign-ins.

### Signing

Android only installs signed APKs. Sideloaded builds are signed with
`android/app/gottago-beta.jks`, a **shared beta key** committed to the repo so every
CI build matches. Because the repo is public, anyone could sign an APK with that key,
so only hand out APKs you built yourself.

For the Play Store, make your own private upload key (never commit it):

```bash
keytool -genkeypair -v -keystore gottago-upload.jks -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 gottago-upload.jks   # paste into the secret below
```

Then add repo secrets `GOTTAGO_KEYSTORE_BASE64`, `GOTTAGO_KEYSTORE_PASSWORD`,
`GOTTAGO_KEY_ALIAS`, `GOTTAGO_KEY_PASSWORD`. CI uses that key automatically once the
secrets exist. Switching keys means testers uninstall the beta once.
For Play, build an app bundle: `flutter build appbundle`.

## 3. Website

- CI builds the web app on every push (artifact `GottaGo-web`).
- On `main`, it deploys to **GitHub Pages**. One-time setup: **Settings → Pages →
  Source: GitHub Actions**. The site goes live at
  `https://abstrusegoose.github.io/Gotta-Go/`.
- On web, location works over HTTPS once the visitor allows it.

## Local development

```bash
flutter pub get
flutter run -d chrome          # web
flutter run                    # attached Android phone/emulator
flutter test
```

Point at a different Supabase project without editing code:

```bash
flutter run --dart-define=SUPABASE_URL=https://xyz.supabase.co \
            --dart-define=SUPABASE_KEY=your-anon-or-publishable-key
```

## Before a public launch

- **Map tiles**: the default is OpenStreetMap's free tile server, which is fine for
  a beta but not for heavy traffic. Switch to MapTiler, Stadia or Mapbox with
  `--dart-define=TILE_URL=…` (and `TILE_ATTRIBUTION`).
- **Google sign-in**: not wired up in v1 (email works everywhere). Adding it needs a
  Google Cloud OAuth client and the release key's SHA-1.
- **Play Store**: privacy policy URL, content rating questionnaire, data-safety form
  (collects email, approximate/precise location while in use, and photos the user uploads).
