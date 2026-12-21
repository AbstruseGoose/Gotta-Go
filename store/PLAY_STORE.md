# Publishing GottaGo on Google Play

Account: **organization** (Abstruse Networks LLC, with its D-U-N-S number).
Package name: `com.abstrusenetworks.gotta_go`.

## 1. One-time: the upload key

The App Bundle for Play is signed with a private **upload key** (the sideloaded
APK keeps using the shared beta key, so beta installs still update).

On your computer (needs Java; Android Studio includes `keytool`):

```bash
keytool -genkeypair -v -keystore gottago-upload.jks -alias gottago-upload \
  -keyalg RSA -keysize 4096 -validity 10000
```

Pick a strong password and keep the file and password somewhere safe (password
manager + a backup). Then add four secrets at
GitHub → Settings → Secrets and variables → Actions → New repository secret:

| Secret | Value |
|---|---|
| `GOTTAGO_KEYSTORE_BASE64` | output of `base64 -w0 gottago-upload.jks` (macOS: `base64 -i gottago-upload.jks`) |
| `GOTTAGO_KEYSTORE_PASSWORD` | the keystore password |
| `GOTTAGO_KEY_ALIAS` | `gottago-upload` |
| `GOTTAGO_KEY_PASSWORD` | the key password (same as above unless you chose another) |

From then on every release tag also builds **GottaGo-vX.Y.Z-play.aab**: open the
tag's run under Actions → Artifacts → `GottaGo-play-bundle`.

In Play Console, keep **Play App Signing** on (default): Google holds the real
signing key, you upload with the upload key.

## 2. Store listing

**App name:** GottaGo

**Short description (80 max):**
Find clean bathrooms near you. Rate them, earn points, build your throne.

**Full description:**

GottaGo is the community map of public bathrooms — built by people who've been
there.

FIND ONE FAST
• See bathrooms near you on the map, sorted by distance
• Ratings for cleanliness, supplies and privacy, plus hours and access notes
• Amenities at a glance, like accessible stalls and changing tables
• Photos, check-in tallies and the latest reports so you know before you go

ADD AND RATE
• Add a bathroom in seconds from where you're standing
• Rate it, upload photos, leave a note on the stall wall
• Report problems so the map stays accurate

PLAY ALONG
• Earn Flush Points for helpful contributions
• Climb the ranks from Rookie to Golden Plunger
• Spend points in the Throne Shop: era thrones, colours, decor and limited-time
  seasonal extras for your pixel bathroom avatar
• Weekly leaderboard

KEPT CLEAN
• Reports go to a team of moderators
• Block anyone whose posts you don't want to see
• No ads. No tracking.

**Category:** Maps & Navigation · **Tags:** travel, local
**Contact email:** support@abstrusenetworks.com
**Website:** https://abstrusegoose.github.io/Gotta-Go/
**Privacy policy:** https://abstrusegoose.github.io/Gotta-Go/privacy.html

**Graphics** (in this folder): `icon-512.png`, `feature-graphic-1024x500.png`.
Screenshots: at least 2 phone screenshots (1080×1920 or similar) — the map,
a bathroom page, the Throne Builder.

## 3. App content (Policy → App content)

- **Privacy policy:** the URL above.
- **App access:** "All or some functionality is restricted" → give a test
  account (make one, e.g. `playreview`, accept the terms, leave it as a regular
  user) with its email + password, and note: "Browsing works without signing in."
- **Ads:** No ads.
- **Content rating:** questionnaire → category *Reference, News, or Educational*
  (or *Social*); answer **Yes** to "users can interact / share user-generated
  content", **Yes** to "shares user location with other users" only if asked about
  bathroom locations (pins are places, not users' live location — answer No for
  user location sharing). No violence, sexual content, gambling, drugs.
- **Target audience:** 13+ (not designed for children).
- **News app:** No. **Health app:** No. **Government app:** No. **Financial features:** None.
- **Data safety:**

  | Data type | Collected | Shared | Why | Optional? |
  |---|---|---|---|---|
  | Email address | Yes | No | Account management | Required for an account |
  | User IDs (username) | Yes | No | App functionality, account management | Required for an account |
  | Approximate & precise location | Yes | No | App functionality (on-site checks for adding, rating, check-in) | Optional |
  | Photos | Yes | No | App functionality (bathroom photos) | Optional |
  | Other user-generated content (reviews, notes) | Yes | No | App functionality | Optional |
  | App interactions (check-ins, votes) | Yes | No | App functionality | Optional |

  - Data is **encrypted in transit**: Yes.
  - Users can **request deletion**: Yes — in app, and at
    https://abstrusegoose.github.io/Gotta-Go/delete-account.html
  - No data is sold or used for ads; no analytics.

## 4. Release

1. Production → Countries: United States (add more later).
2. Create release → upload the `.aab` → release notes → Review → Start rollout.
3. Review usually takes a few days for a new app.

Updates afterwards: bump `version:` in `pubspec.yaml`, tag `vX.Y.Z`, upload the
new `.aab`. The Play build (`STORE=play`) sends people to the Play Store for
updates instead of the APK.
