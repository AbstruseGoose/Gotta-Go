# GottaGo

<p align="center">
  <a href="https://abstrusegoose.github.io/Gotta-Go/"><b>🌐 Open the web app</b></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/AbstruseGoose/Gotta-Go/releases/latest/download/GottaGo.apk"><b>📱 Download the Android APK</b></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/AbstruseGoose/Gotta-Go/releases">All releases</a>
</p>

> **Installing the APK:** open the downloaded file on your phone and allow
> "Install unknown apps" for your browser when Android asks. New versions install
> over the old one.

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
    Orbit 3000 (150). Buying one brings its matching room (floor, walls, art, colours).
- **Flush Points wallet (v3)**: earn points, save up, spend them in the Throne Shop.
  Anything bought is owned for good. Rate +1 (detailed +2); add a bathroom +1,
  +1 with a photo, +1 with details. Bonuses: Fresh Check, First Flush, Status Report,
  Helpful (3 helpful votes), Weekly Streak (+3). Points land right away. Guardrails:
  one rating per bathroom per 30 days, only within ~150 m, hand-placed pins don't earn,
  15 earned points a day max, points taken back (even below zero) when a moderator
  removes or hides a post.
- **Decor**: toilet paper (spare rolls free, holder 15), bath mat (contour 15, round 15,
  shag 30) and plunger (classic 10, bellows 20), each in any colour, or switched off.
  Accounts from before the split keep their holder, contour mat and plunger.
- **Photos**: add up to 10 at once; each keeps the date it was taken and the camera
  (read from the photo), shown on the photo. Tap one for a full-screen gallery: swipe
  left/right, pinch to zoom.
- **Check-ins**: "I'm here" on a bathroom page (on site, once every 4 hours). Every
  bathroom shows its visit tally: visits, people, last visit, and your own.
- **Writing on the stall**: short comments (280 characters, 8 marker colours) on each
  bathroom. Long-press to report or delete; reports go to the moderation pool.
- **Update notices** (Android): the app compares itself with the newest GitHub
  release and shows "Update ready" with what's new and a button to the APK. It never
  installs anything itself (Play Store rules). To force very old versions to update,
  set `min_android_version` in Supabase → Table Editor → `app_config`. Play Store
  builds: add `--dart-define=STORE=play` and the button opens the Play listing instead.
- **Google Play basics**: Terms of Use accepted at sign-up (and once by existing
  players), block players, delete your account in the app or on the web, privacy
  policy and terms pages (`web/privacy.html`, `web/terms.html`,
  `web/delete-account.html`). Publishing steps: `store/PLAY_STORE.md`.
- **Moderation pool**: new unverified bathrooms and reports go into one shared pool
  (Moderation → Pool). The first moderator or admin to tap TAKE IT claims an item and
  it leaves everyone else's list, live. Verify / hide / resolve / dismiss finishes it;
  LET GO (or 30 idle minutes) puts it back. Bathrooms added by staff are verified
  automatically. The shield icon shows how many are waiting.
- **Staff perks**: admins own every shop item. Moderators and admins earn points for
  hand-placed pins and off-site ratings (the 15-a-day cap still applies).
- **Seasonal drops**: limited-time extras with a sale window (Throne Builder →
  SEASONAL tab). Owners keep them after the drop ends. Up to 3 worn at once.
- **Ranks** (status, from lifetime points earned; spending never lowers them):
  Rookie 0 · Regular 10 · Scout 25 · Inspector 50 · Connoisseur 100 · Royal Flush 200 ·
  Porcelain Knight 350 · Duke of Loo 500 · Throne Legend 750 · Flush Emperor 1000 ·
  Golden Plunger 1500.
- **Leaderboard**: week / month / all time, by earned points (not bought, not spent).
- **Buying points with money**: the database is ready (`point_purchases`,
  `credit_points`), payments aren't built yet. `credit_points` can only be called
  server-side with the service key (a Stripe or Google Play Billing webhook).

### Dropping a seasonal extra

1. Draw the layer as a 480×450 transparent PNG on the 3-pixel grid, or an animated
   GIF for movement (see `web/shop/winter-2026/`; `tools` scripts made those). It's
   drawn full-size over the room.
2. Host it: Supabase **Storage → shop-art** (public; admins can upload), or commit it
   under `web/shop/` so it deploys with the website.
3. Add it in **SQL Editor**:

   ```sql
   insert into public.catalog_items
     (slot, id, name, note, price, sort_order, season, layer, art_url, available_from, available_until)
   values ('extra', 'v27_hearts', 'Heart Garland', 'For your valentine', 40, 110,
     'Valentine''s 2027', 'back', 'https://…/hearts.png',
     '2027-02-07 00:00-05', '2027-02-15 00:00-05');
   ```

   `layer` is `back` (behind the throne) or `front` (over everything). Every app shows
   it next time the Throne Builder opens; no app update needed.

## 1. Set up the database (once)

In the Supabase dashboard for the project, open **SQL Editor**:

1. If the old prototype tables are there, run `supabase/reset_legacy.sql`.
   **It deletes the prototype's bathrooms/reviews/photos.** Auth accounts are kept.
2. Run `supabase/migrations/20261217000000_init.sql`, then
   `supabase/migrations/20261218000000_players.sql`, then
   `supabase/migrations/20261220000000_wallet_shop.sql`, then
   `supabase/migrations/20261221000000_accessory_prices.sql`, then
   `supabase/migrations/20261222000000_staff_perks.sql`, then
   `supabase/migrations/20261223000000_mod_queue.sql`, then
   `supabase/migrations/20261224000000_social.sql`, then
   `supabase/migrations/20261225000000_app_config.sql`, then
   `supabase/migrations/20261226000000_play_ready.sql`.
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
- Points and the shop are enforced in the database too: players can't edit their
  wallet, verify their own bathrooms, wear something they don't own, or buy past
  their balance or after a drop ends (`buy_items` is all-or-nothing).
- RPCs used by the app: `bathrooms_in_view`, `nearby_bathrooms`,
  `possible_duplicates`, `set_user_role`, `leaderboard`, `username_available`,
  `verify_bathroom`, `grant_points`, `buy_items`, `grant_item`.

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
