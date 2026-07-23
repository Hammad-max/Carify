# Carify

> **Buy, sell and chat about cars and parts.** A Flutter web app + Node/Express + Firebase Auth + MongoDB, exposed to the public internet via a Cloudflare quick tunnel.

This README is the **single source of truth** for the repo. It documents every meaningful file, every endpoint, every viewmodel, *and* every step needed to bring this stack up from a clean Windows machine. Run `run.cmd` for the happy path — read the rest if anything misbehaves.

The honest parts are not glossed over. See **§ Things to know up front**.

---

## TL;DR

| | |
|---|---|
| **Frontend** | Flutter **3.44.0** / Dart **3.12.0**, **web only** (mobile dirs removed), Stacked MVVM, CanvasKit renderer |
| **Backend** | Node **v26 (or v20+)** / Express 4 / Mongoose 7 / `jose` (Firebase JWKS) / `helmet` / `express-rate-limit` — *also* serves the Flutter web bundle as static |
| **Auth** | Firebase Auth (single source of identity). Server verifies Firebase ID tokens against the public JWKS — **no service-account key** in the repo |
| **Data** | Local **MongoDB 8.0.4** at `127.0.0.1:27017`, data dir `C:\Users\Vuka\dev\mongodb-data`. Falls back to `mongodb-memory-server` only if `MONGO_URL` is unset *and* the launcher isn't used |
| **Public URL** | `cloudflared tunnel --url http://localhost:3000` → new `*.trycloudflare.com` per run |
| **Image storage** | Cloudinary unsigned upload preset `ml_default` on cloud `dbhsvbsjj` |
| **Roles** | Buyer (`Buyer Type`), Seller (`Seller Type`), Admin (server-decided from `ADMIN_EMAILS` allowlist) |
| **Firebase project** | `carify-1a63a` |
| **Hardcoded admin** | `admin@carify.com` / `@dmin12345` — see § Hardcoded admin |
| **Launcher** | `run.cmd` — stops any prior carify processes, then starts MongoDB + Node backend + cloudflared in one shell |
| **Status** | Demo-grade web app with production-shape hardening (helmet, rate-limit, role gates, JWKS-verified auth, migrations, pagination) |

---

## One-command bring-up

```
C:\Users\Vuka\Downloads\carify\run.cmd
```

What it does, in order:

1. Stops anything listening on `:27017` / `:3000` and any stray `cloudflared.exe`.
2. Starts `mongod` (`C:\Users\Vuka\dev\mongodb\bin\mongod.exe`) with `--dbpath C:\Users\Vuka\dev\mongodb-data` and waits for `127.0.0.1:27017`.
3. Starts `node "server apis"\index.js` with `MONGO_URL=mongodb://127.0.0.1:27017/carify` and waits for `GET /healthz` → 200.
4. Runs `cloudflared.exe tunnel --url http://localhost:3000` **in the foreground** so the public URL prints right in front of you.
5. On Ctrl+C, a `finally` block + `PowerShell.Exiting` handler stops MongoDB, the backend and cloudflared together — no orphans.

Logs land in `.run-logs/` next to the script (`mongod.log`, `backend.out.log`, `backend.err.log`).

> Free `*.trycloudflare.com` URLs are intentionally throwaway — each `run` gets a new hostname. For a stable hostname you need `cloudflared tunnel login` and a Cloudflare-managed domain.

---

## Hardcoded admin

`admin@carify.com` / `@dmin12345` is the **only** unverified-email account that's allowed past the login gate. Every other account must verify its email (the snackbar **"Please verify your email before login"** fires if not).

- The email is hardcoded in two places that must stay in lock-step:
  - `server apis/middleware/auth.js` — `ADMIN_EMAILS` default `'admin@carify.com,admin@admin.com'` (server-side admin authority)
  - `lib/ui/views/auth/login/login_viewmodel.dart` — `_kAdminBypassEmail = 'admin@carify.com'` (client-side verification bypass)
- The Firebase Auth account itself was created out-of-band via Identity Toolkit REST. To recreate after a Firebase project wipe:
  ```
  curl -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=<WEB_API_KEY>" ^
       -H "Content-Type: application/json" ^
       -d "{\"email\":\"admin@carify.com\",\"password\":\"@dmin12345\",\"returnSecureToken\":true}"
  ```
  The `WEB_API_KEY` is in `lib/firebase_options.dart`.
- The Mongo profile auto-creates on first sign-in: `/me` sees the JWT has an admin email, finds no Mongo row, and inserts a placeholder `{ name: 'Admin', type: 'Buyer Type' }`. No seed step needed.

---

## Replicate from scratch (one-time setup)

These are the exact paths and versions in use on the maintainer's Windows 11 machine. Adjust the drive letter / username for your box.

### Prerequisites already on disk

- **Node.js** v20+ (tested on v26.1.0) and **npm** (tested on 11.13.0)
- **Git for Windows** (provides `bash`, `curl`, `tar`)

### Install Flutter, MongoDB and cloudflared into `C:\Users\Vuka\dev\`

```
mkdir C:\Users\Vuka\dev
cd /d C:\Users\Vuka\dev

REM ---- Flutter 3.44.0 stable ----
curl -L -o flutter.zip ^
  "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.44.0-stable.zip"
powershell -Command "Expand-Archive -Path .\flutter.zip -DestinationPath ."
del flutter.zip

REM ---- MongoDB 8.0.4 (community, portable) ----
curl -L -o mongodb.zip "https://fastdl.mongodb.org/windows/mongodb-windows-x86_64-8.0.4.zip"
powershell -Command "Expand-Archive -Path .\mongodb.zip -DestinationPath .\mongodb-extract"
move mongodb-extract\mongodb-win32-x86_64-windows-8.0.4 mongodb
rmdir mongodb-extract
del mongodb.zip
mkdir mongodb-data
mkdir mongodb-logs

REM ---- cloudflared ----
curl -L -o cloudflared.exe ^
  "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe"
```

After this the `dev` folder contains:

```
C:\Users\Vuka\dev\
├── flutter\               (Flutter SDK; bin\flutter.bat is the entry)
├── mongodb\               (mongod.exe in bin\)
├── mongodb-data\          (persistent DB files)
├── mongodb-logs\          (mongod.log)
└── cloudflared.exe
```

### Put the three on the user PATH (once)

```
powershell -Command "[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'User') + ';C:\Users\Vuka\dev\flutter\bin;C:\Users\Vuka\dev\mongodb\bin;C:\Users\Vuka\dev', 'User')"
```

Open a fresh shell so the new PATH is picked up. Verify:

```
flutter --version
mongod --version
cloudflared --version
```

### Pull dependencies for this project

```
cd /d C:\Users\Vuka\Downloads\carify

REM Flutter
flutter pub get

REM Backend (uses the project-relative "server apis" folder — yes, the space is intentional)
cd "server apis"
npm install
cd ..

REM Build the Flutter web bundle (Express serves build\web)
flutter build web --release --no-tree-shake-icons --dart-define=API_BASE_URL=
```

`--dart-define=API_BASE_URL=` (empty) is the key: it makes the FE use **relative** URLs so the Flutter web bundle and the API are served from the same origin (whatever hostname the user is currently on — localhost in dev, the tunnel host in demo). With a non-empty value the FE would only ever target that one origin.

Now `run.cmd`. Done.

---

## Architecture

```
                 ┌───────────────────────────────────┐
                 │   Cloudflare quick tunnel         │
                 │   *.trycloudflare.com :443        │
                 └────────────────┬──────────────────┘
                                  │  (proxies to localhost:3000)
                                  ▼
                 ┌───────────────────────────────────┐
                 │  Express on :3000                 │
                 │   ┌─ /healthz                     │
                 │   ├─ /register /me /allcar ...    │  ← JSON API (auth required)
                 │   └─ everything else              │  ← serves build/web (Flutter SPA)
                 └────────┬───────────────────┬──────┘
                          │                   │
              middleware/auth.js              │
              verifies Firebase ID token      │
              against public JWKS             │
                          │                   ▼
                          ▼          ┌──────────────────────┐
                 ┌────────────┐      │  Flutter web bundle  │
                 │  MongoDB   │      │  (Stacked MVVM)      │
                 │  :27017    │      │   Login → /me → role │
                 │  (local,   │      │   → /home /shopkeep  │
                 │  on-disk)  │      │      /admin etc.     │
                 └────────────┘      └──────────────────────┘

Sign-in / sign-up / password-reset / verify-email all happen in Firebase Auth
(carify-1a63a). The server never sees a password and holds no service-account key.

Image uploads: FE ───────► Cloudinary (unsigned preset `ml_default`)
```

**Single port, single tunnel.** The Express server in `server apis/index.js` (a) mounts every API router and (b) serves `build/web/` as static, with a `GET *` SPA fallback to `index.html`. That means one `cloudflared tunnel --url http://localhost:3000` exposes the entire app — UI and API behind the same hostname.

**Identity is Firebase.** Sign-in / sign-up / password-reset / verify-email all live in Firebase. The backend never sees a password and has no service-account key.

**Profile + business data is Mongo.** A user's profile is keyed by `firebaseUid`. Cars, products, reminders, carts and chats reference that uid.

---

## Things to know up front

These aren't smells per se — they're project conventions that will save you an hour if you read them now:

1. **The launcher (`run.cmd`) is the only intended way to bring the stack up.** It kills stale processes, starts MongoDB + backend in background, and runs cloudflared in foreground. Ctrl+C cleans everything up.
2. **Local MongoDB is the default**, persisted to `C:\Users\Vuka\dev\mongodb-data`. The legacy `mongodb-memory-server` fallback in `index.js` still works but is only hit when `MONGO_URL` is unset *and* you bypass the launcher.
3. **Email verification is enforced UI-side, not server-side.** `login_viewmodel.dart` blocks unverified accounts; the BE accepts any valid Firebase ID token (verification is a UX choice, not a security boundary). **Only `admin@carify.com` bypasses the gate** — via `_kAdminBypassEmail` in the login viewmodel. The older blanket `--dart-define=ALLOW_UNVERIFIED=true` flag is gone.
4. **Admin authority is an env-var allowlist** (`ADMIN_EMAILS`), with a Firebase custom-claim opt-in (`payload.admin === true`) when you migrate to the Admin SDK. Default is `'admin@carify.com,admin@admin.com'`.
5. **Mobile platforms have been deleted from disk.** No `android/`, `ios/`, `macos/`, `windows/`, `linux/`. `lib/firebase_options.dart` returns the web options unconditionally. To re-add mobile, run `flutterfire configure`.
6. **Stacked codegen output is committed.** `lib/app/app.locator.dart`, `lib/app/app.router.dart`, `*.mocks.dart` — produced by `build_runner`. Treat them as read-only; regenerate with `flutter pub run build_runner build --delete-conflicting-outputs`.
7. The schema field for car distance is **`milage`** (one *L*). It is a string. Numeric-ish fields are strings everywhere on the backend (prices, mileages, quantities). Legacy choice; keep it.
8. The Mongo collection name for cars is **`carschemas`** (because the model is registered as `'carSchema'`) and for products **`productschemas`**. Mongoose's default pluraliser fighting the original schema-name choice. Don't rename without a migration.
9. **Reminder vs Remainder.** API path is `/registerreminder` (correct), but the UI labels say "Remainders" (misspelt — kept for parity with the original design). The Dart helper widget is named `_buildRemainderCard`.
10. The backend directory is literally **`server apis/`** with a space in the name. Mind the quoting in shell scripts.
11. **Rate limits and helmet apply by default.** Disable for trusted internal traffic via `RATE_LIMIT_DISABLED=1`; bump via `RATE_LIMIT_GENERAL_MAX` / `RATE_LIMIT_WRITE_MAX`.
12. **`build/web/` is part of the runtime contract.** Express looks for it next to the backend at `../build/web` and serves it as the SPA. Always re-run `flutter build web --dart-define=API_BASE_URL= --no-tree-shake-icons` after changing Dart code.
13. The `--no-tree-shake-icons` build flag is required — without it `flutter build web` fails with `IconTreeShakerException: Font subsetting failed` on the current set of icon packs (`iconsax` + Material). Keep the flag in your build commands.

---

## Tooling

| | |
|---|---|
| **Flutter** | 3.44.0 stable, channel `stable`, framework rev `559ffa3f75` |
| **Dart** | 3.12.0 stable |
| **Node** | v26.1.0 (Node 20+ also works) |
| **npm** | 11.13.0 |
| **MongoDB** | 8.0.4 community, run as portable from `C:\Users\Vuka\dev\mongodb\bin\mongod.exe` |
| **cloudflared** | 2026.5.0 — quick-tunnel mode (no Cloudflare account needed) |
| **OS tested on** | Windows 11 |
| **Browser tested on** | Chrome (CanvasKit) |

`pubspec.yaml` declares Dart SDK `>=3.0.3 <4.0.0`. Flutter 3.44.x is the floor.

---

## What `run.cmd` actually does

`run.cmd` is a thin wrapper that invokes `run.ps1` with `-ExecutionPolicy Bypass` so PowerShell doesn't refuse to run an unsigned script.

`run.ps1` (in the project root) is the launcher proper. Key logic:

- **Cleanup pass:** uses `Get-NetTCPConnection -LocalPort 27017/3000` to find the owning PID of anything on those ports and `Stop-Process -Force` it. Also kills any `cloudflared.exe`. Idempotent.
- **MongoDB:** starts `mongod` via `Start-Process -WindowStyle Hidden` with `-PassThru` so the PID is captured. Logs to `.run-logs/mongod.log`. Polls `Test-NetConnection -Port 27017` up to 30 s until it accepts connections.
- **Backend:** `Start-Process node index.js` with `MONGO_URL=mongodb://127.0.0.1:27017/carify`, `cwd` = `server apis/`, stdout → `.run-logs/backend.out.log`, stderr → `.run-logs/backend.err.log`. Polls `GET /healthz` until 200.
- **Tunnel:** `& $CLOUDFLARED tunnel --url http://localhost:3000` runs in the foreground (so the random `*.trycloudflare.com` URL prints into the same shell window).
- **Teardown:** the cloudflared call sits inside a `try/finally`; the `finally` and a `PowerShell.Exiting` engine event both call `Stop-All`, which kills the MongoDB and backend PIDs we captured plus any `cloudflared.exe`. So Ctrl+C cleans up everything.

If `run.cmd` is overkill — say, you only want the backend without cloudflared — just `node index.js` from inside `server apis/` after starting `mongod` manually.

---

## Hardcoded constants / build flags

### Frontend build flags (compile-time, via `--dart-define`)

| Flag | Default | Effect |
|---|---|---|
| `API_BASE_URL` | `http://localhost:3000` | Backend base URL. **Build with `--dart-define=API_BASE_URL=` (empty) so the bundle uses relative URLs and works through any tunnel hostname.** |

> The older `ALLOW_UNVERIFIED` flag was removed — it bypassed the email-verification gate for *all* users which was too permissive. The admin-only bypass via `_kAdminBypassEmail` replaced it.

### Server env vars

| Var | Default | Notes |
|---|---|---|
| `PORT` | `3000` | HTTP port |
| `MONGO_URL` | *unset → falls back to in-memory* | Set to `mongodb://127.0.0.1:27017/carify` for local persistence (this is what `run.cmd` does) |
| `FIREBASE_PROJECT_ID` | `carify-1a63a` | Must match the Firebase project clients sign in to |
| `ADMIN_EMAILS` | `'admin@carify.com,admin@admin.com'` | CSV, case-insensitive |
| `RATE_LIMIT_GENERAL_MAX` | `1000` | Per 15 min per IP |
| `RATE_LIMIT_WRITE_MAX` | `400` | Per 15 min per IP, applied additionally to write endpoints |
| `RATE_LIMIT_DISABLED` | *unset* | Set to `1` to skip rate limiting entirely |

### Frontend runtime keys (`SharedPreferences`)

| Key | Used for |
|---|---|
| `firebaseUid` | Compared with `details['uid']` in `isOwner()` |
| `email`, `name`, `number`, `img` | Cached for offline UI |
| `type` | `'Buyer Type'` / `'Seller Type'` |
| `auth` | Boot guard so a refreshed tab routes correctly |

---

## Branding & loading UX

- `web/index.html` shows a **branded splash** while Flutter loads — full-screen `#0F1A3C` background with the Carify logo + glowing **CARIFY** wordmark + spinner. Fades out smoothly the moment Flutter's `runApp` resolves. A 20 s watchdog hides the splash even if Flutter never signals ready, so users are never stranded.
- Diagnostic boot stages still log to `console.log` (`[boot] ...`) for dev debugging, but **never** appear in the rendered page.
- `web/favicon.png` + `web/icons/Icon-{192,512}.png` + maskable variants were all regenerated from `assets/logo.png` onto the `#0F1A3C` background, so the browser tab, splash, and login screen all read as one piece of branding. (The default Flutter butterfly icons are gone.)

---

## Repo layout

```
.
├── README.md                        ← you are here
├── analysis_options.yaml            ← lints: `package:flutter_lints/flutter.yaml`
├── devtools_options.yaml            ← Flutter DevTools extension config (empty)
├── firebase.json                    ← FlutterFire CLI metadata (mobile refs are stale but harmless)
├── pubspec.yaml + pubspec.lock      ← Flutter deps
├── stacked.json                     ← Stacked code generator paths
├── run.cmd                          ← single-command launcher (calls run.ps1)
├── run.ps1                          ← PowerShell launcher: kills prior procs, starts mongod + node, runs cloudflared in foreground
│
├── assets/                          ← fonts (Ethnocentric, Saira_Condensed, SourceSans3, Saira-BlackItalic, Slugs Racer) + images (Lamborghini hero, CARIFY logo source)
│
├── web/                             ← Flutter web entry
│   ├── index.html                   ← bootstraps flutter_bootstrap.js; branded splash overlay (no debug overlay anymore)
│   ├── manifest.json                ← PWA manifest (name: Carify, theme #00CCFF)
│   ├── favicon.png                  ← Carify logo (regenerated from assets/logo.png)
│   └── icons/                       ← PWA icons (192/512/maskable, Carify-branded)
│
├── lib/                             ← Flutter source (see § Frontend deep dive)
│
├── server apis/                     ← Node/Express backend (yes, space in name)
│   ├── index.js                     ← entry; resolves Mongo URI; runs migrations; mounts /healthz + static SPA; listens
│   ├── app.js                       ← Express app: helmet, body-parser, cors, rate-limit, routers, error middleware
│   ├── config/db.js                 ← Mongoose init wrapper
│   ├── middleware/auth.js           ← JWKS-based Firebase ID-token verifier + requireAdmin + requireRole
│   ├── model/                       ← Mongoose schemas
│   ├── routers/                     ← Express routers (user, car, product, cart, chat, reminder)
│   ├── migrations/                  ← in-house schema-migration runner + dated files
│   │   ├── runner.js
│   │   └── files/2026-05-15-drop-deviceid.js
│   ├── tests/                       ← jest unit tests
│   │   └── auth.test.js
│   └── package.json
│
├── test/                            ← Flutter test scaffolds (mostly placeholders) + one real test
│   └── viewmodels/cardetails_viewmodel_test.dart   ← real test: isOwner logic
│
├── tools/
│   └── seed_demo.sh                 ← (legacy) bash seeder; left in tree but unused — see note below
│
├── build/web/                       ← production build output (regenerated by `flutter build web`)
└── .run-logs/                       ← runtime logs from run.cmd (mongod.log, backend.out.log, backend.err.log)
```

> `tools/seed_demo.sh` is a *legacy* seeder from before the admin-only verification bypass landed. It creates Firebase users via REST with `emailVerified: false`. Those users now can't get past the FE login gate (only `admin@carify.com` can). Either delete the script, rework it to call `accounts:update` for `emailVerified=true`, or just don't run it.

---

## Recent changes (vs the pre-handover baseline)

If you're comparing this checkout against an earlier copy:

| Area | Before | Now |
|---|---|---|
| Flutter | 3.41.9 / Dart 3.11.5 | 3.44.0 / Dart 3.12.0 |
| MongoDB | `mongodb-memory-server` (ephemeral) | Local 8.0.4 at `127.0.0.1:27017` (`run.cmd` wires `MONGO_URL`) |
| Admin email | `admin@admin.com` (+ password `carify1234` via seeder) | `admin@carify.com` / `@dmin12345` (hardcoded, no seeder needed) |
| Email-verify bypass | Compile-time `--dart-define=ALLOW_UNVERIFIED=true` for everyone | Hardcoded `_kAdminBypassEmail` — admin only, no flag |
| Serving the SPA | Separate `python -m http.server 8000` | Express serves `build/web` itself (single port `:3000`) |
| Public exposure | Manual | `cloudflared tunnel --url http://localhost:3000` baked into `run.cmd` |
| Health check | `GET /` (text "Carify API up") | `GET /healthz` (JSON); `/` now returns the SPA |
| `web/index.html` | Cyan-on-blue diagnostic boot-log overlay visible to all visitors | Branded Carify splash (logo + wordmark + spinner) that fades on `runApp` |
| Tab + PWA icons | Default Flutter butterfly | Generated from `assets/logo.png` onto `#0F1A3C` |
| Bring-up | Three terminals + manual seed | Single `run.cmd` |

`server apis/index.js`, `server apis/middleware/auth.js`, `web/index.html` and `lib/ui/views/auth/login/login_viewmodel.dart` are the files that changed.

---

## Run the tests

```
REM Backend unit tests (jest, 8 cases)
cd "server apis"
npm test

REM Frontend viewmodel tests (flutter, 5 cases)
cd ..
flutter test test\viewmodels\cardetails_viewmodel_test.dart
```

The 8 jest cases lock the auth-middleware contract (Bearer parsing, JWKS rejection, requireAdmin, requireRole).
The 5 flutter cases lock `CardetailsViewModel.isOwner` — the gate between "show Mark Sold + Delete" vs "show Chat".

---

## Frontend deep dive

### Entry + app shell

#### `lib/main.dart`
- Installs `FlutterError.onError` + `PlatformDispatcher.instance.onError` so every uncaught error prints to the browser console.
- Overrides `ErrorWidget.builder` so a build-failure renders the stack trace **inside the app** rather than as a grey rectangle.
- `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` in a try/catch — Firebase failure must never block boot.
- `setupLocator()` registers `BottomSheetService`, `DialogService`, `NavigationService`, `ShareprefsService`, `FireService`.
- `ShareprefsService.init()` is awaited with a 2-second timeout so a stuck platform channel can't block first paint.
- `runApp(const MainApp())` — FlexColorScheme dark (`flutterDash` scheme, surface `#0F1A3C`).
- Initial route: `Routes.loginView`. Theme mode: dark only.

#### `lib/firebase_options.dart`
Returns the web `FirebaseOptions` unconditionally. Mobile entries deleted along with the platform dirs.

#### `lib/app/app.dart`
The Stacked annotation file: declares routes (HomeView, LoginView, SignupView, AdminView, ShopkeeperView, AboutView, CardetailsView, ProductdetailsView, CartView, OrdersView, AllchatView, ChatingViewView), service singletons (BottomSheetService, DialogService, NavigationService, ShareprefsService, FireService), bottomsheets, dialogs. **Drives `flutter pub run build_runner build` codegen.**

#### `lib/app/app.locator.dart`, `app.router.dart`, `app.bottomsheets.dart`, `app.dialogs.dart` *(generated)*
Hand-edits forbidden. Regenerate via `build_runner`.

### Services

#### `lib/services/fire_service.dart`
Wraps `FirebaseAuth.instance` so it can be looked up via the Stacked locator (`_firebase.auth.sendPasswordResetEmail(...)`).

#### `lib/services/shareprefs_service.dart`
Cross-platform key/value cache backed by `SharedPreferencesAsync` with an in-memory mirror. Public API is **synchronous** (`readString`, `setString`, `remove`, `contains`) because every existing caller assumes sync reads. `init()` preloads keys at app boot. Disk writes are fire-and-forget; cache is the source of truth in-session.

### API helpers

#### `lib/ui/common/apihelper/apihelper.dart`
Static façade over every backend endpoint.

- **Header builder**: `_authHeaders({forceRefresh})` attaches `Authorization: Bearer <Firebase ID token>` for the current user.
- **Base URL**: `apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3000')`. **Build the FE with `--dart-define=API_BASE_URL=` (empty) so URLs become same-origin relative paths and the tunnel just works.**
- **Custom exceptions**: `ProfileMissingException` (404 on `/me`), `ApiException` (everything else).

**Public methods grouped by domain (all `static`, all return `Future<...>`):**

| Group | Method | Purpose |
|---|---|---|
| user | `registration(name, number, img, type, ctx) → bool` | `POST /register` |
| | `me() → Map?` | `GET /me`; throws ProfileMissingException on 404 |
| | `findOne({uid, email}) → Map` | `POST /findone` — used by chat name lookup |
| | `allUsers() → List` | `POST /allusers` (admin-only) |
| | `deleteUser(id) → bool` | `POST /deleteusers` (admin-only) |
| car | `registerCar(...14 args, ctx) → bool` | `POST /registercar` |
| | `allCar() → List` | `POST /allcar` |
| | `statusChange(id, status) → bool` | `POST /statuschange` |
| | `deleteCar(id) → bool` | `POST /deletecar` |
| | `findonecar(id) → Map` | `POST /findonecar` |
| product | `registerProduct(title, des, img, price, ctx) → bool` | `POST /registerproduct` (Seller-or-admin) |
| | `allProducts() → List` | `POST /allproduct` |
| | `statusChangeProduct(id, status) → bool` | `POST /statuschangeproduct` |
| | `deleteProduct(id) → bool` | `POST /deleteproduct` |
| | `findoneproduct(id) → Map` | `POST /findoneproduct` |
| cart | `registercart(pid, quantity, type, ctx) → bool` | `POST /registercart` |
| | `allcart() → List` | `POST /allcart` |
| | `changecartproduct(id, quantity) → bool` | `POST /changecartproduct` |
| | `deletecart(id) → bool` | `POST /deletecart` |
| | `checkout() → bool` | `POST /checkout` |
| reminder | `registerReminder(title, des, date, freq, ctx) → bool` | `POST /registerreminder` |
| | `allReminder() → List` | `POST /allreminder` |
| | `updateRemDate(id, date) → bool` | `POST /updateremdate` |
| | `deleteReminder(id) → bool` | `POST /deletereminder` |
| chat | `registerChat(did) → Map` | `POST /registerchat` |
| | `allChatByid(id) → Map` | `POST /allchatbyid` |
| | `allChatBydid() → List` | `POST /allchatbydid` |
| | `addChat(id, data) → bool` | `POST /addchat` |

#### `lib/ui/common/apihelper/cloudinaryhelper.dart`
`uploadFileToCloudinary(XFile)` reads bytes from an `image_picker` `XFile` and uploads via `CloudinaryFile.fromBytesData`. Returns the secure URL. Works on every platform (no filesystem paths).

### Views (Stacked MVVM)

Every view follows `*_view.dart` (widget) + `*_viewmodel.dart` (state/logic).

| Route | View + ViewModel | Role | Notable behaviour |
|---|---|---|---|
| `/login-view` | `auth/login/login_view` + `login_viewmodel` | All | Validates email + password, signs in to Firebase, gates on `emailVerified` (admin email `admin@carify.com` bypasses), fetches `/me`, routes by role. Stores `firebaseUid`, `email`, `name`, `number`, `img`, `type`, `auth='true'` in SharedPreferences. `forgetpassword(ctx)` calls `FirebaseAuth.sendPasswordResetEmail` (no `ActionCodeSettings` — Firebase's hosted action handler is fine). |
| `/signup-view` | `auth/signup/signup_view` + `signup_viewmodel` | All | Validates form, creates Firebase user, sends verification email, uploads pic to Cloudinary, calls `ApiHelper.registration(...)`. **On any failure after Firebase user creation, rolls back via `userCredential.user?.delete()`** so the email can be reused. |
| `/home-view` | `home/home_view` + `home_viewmodel` | Buyer | Hero (`HeaderContent1`) + Remainders + Categories + cars list + products list + footer. |
| `/shopkeeper-view` | `shopkeeper/shopkeeper_view` + `shopkeeper_viewmodel` | Seller | "Sell Your Products Here!" + "Your Products" grid. Nav: Chats / Add Product / About Us. |
| `/admin-view` | `admins/admin/admin_view` + `admin_viewmodel` | Admin | Approval queue + user management. Nav: Chats / Users / About Us. |
| `/cardetails-view` | `cardetails/cardetails_view` + `cardetails_viewmodel` | All | Branches on `type`: `"u"` (owner sees Mark Sold + Delete, non-owner sees Chat) and `"a"` (admin approve/reject). `isOwner(uid)` compares against `sharedpref.readString("firebaseUid")`. |
| `/productdetails-view` | `productdetails/productdetails_view` + `productdetails_viewmodel` | All | Same shape as cardetails. |
| `/cart-view` | `cart/cart_view` + `cart_viewmodel` | Buyer | Lists cart items. Methods: `removeFromCart`, `increaseQuantity`, `decreaseQuantity`, `checkout(ctx)`. |
| `/orders-view` | `orders/orders_view` + `orders_viewmodel` | Buyer | Past orders (cart items with `isbook='true'`). |
| `/allchat-view` | `chat/allchat/allchat_view` + `allchat_viewmodel` | All | List of all chats; each item resolves the other party's name via `ApiHelper.findOne(uid: ...)`. |
| `/chating-view-view` | `chat/chattingview/chattingview_view` + `chattingview_viewmodel` | All | 1:1 chat thread; header shows the other party's name; each message labeled by sender. Input → `ApiHelper.addChat(id, {body, sendby, date})`. |
| `/about-view` | `about/about_view` + `about_viewmodel` | All | Marketing page; empty viewmodel. |

### Widgets (`lib/ui/widgets/common/`)

| Widget | Role |
|---|---|
| `addcars/` | Modal to register a new car (image picker, all required fields) |
| `addproduct/` | Modal to register a new product (parts/accessories) |
| `addremainder/` | Modal to register a new maintenance reminder |
| `btn/` | Themed button wrapper |
| `chatover/` | Bottom chat-bubble icon (visible on every view) |
| `fullimageview/` | Full-screen image viewer with pinch-zoom |
| `searchbar/` | Top-bar search input |
| `usercard/` | User card for Admin's All Users panel |
| `users/` | All-users grid layout |

---

## Backend deep dive

The backend lives in **`server apis/`**. Identity (passwords, verification, password reset) is delegated to Firebase Auth — the server only verifies JWTs and stores profile + business data.

### Entry, middleware, security

#### `server apis/index.js`
- `process.on('unhandledRejection')` and `process.on('uncaughtException')` log and **keep the process running** (Node 25/26 was killing the server on a single malformed-JSON request without these).
- `resolveMongoUri()` — uses `MONGO_URL` env if set, otherwise spins up `mongodb-memory-server` (data lost on restart). `run.cmd` always sets `MONGO_URL=mongodb://127.0.0.1:27017/carify` so the local mongod is used; the in-memory fallback only triggers if someone starts `node index.js` by hand without the env var.
- After `db.init(uri)`, runs `migrations.run()`, then:
  - Mounts `GET /healthz` → `{status:true, message:'Carify API up'}` (public, no auth).
  - Serves `path.resolve(__dirname, '..', 'build', 'web')` via `express.static`.
  - Adds an SPA fallback: any GET without a file extension that wasn't matched by an API route returns `build/web/index.html` so client-side routing (`/#/admin-view` etc.) works after a refresh.
- `app.listen(PORT || 3000)`.

#### `server apis/app.js`
- Express app with **`helmet({ contentSecurityPolicy: false })`** (CSP disabled because it conflicts with the Flutter web bootstrap; everything else helmet enables stays on).
- `bodyParser.json({ limit: '1mb' })`, `cors()`.
- **`express-rate-limit`** — two limiters:
  - **General** (1000 req / 15 min / IP, configurable via `RATE_LIMIT_GENERAL_MAX`) — applied to every route.
  - **Write** (400 req / 15 min / IP, configurable via `RATE_LIMIT_WRITE_MAX`) — applied additionally to write endpoints listed above.
  - Set `RATE_LIMIT_DISABLED=1` to skip both (only for trusted internal networks).
- Mounts all six routers at `/`.
- Centralised error middleware: catches `err.type === 'entity.parse.failed'` and returns `400 { status: false, message: 'invalid JSON in request body' }`, otherwise logs and returns `500`.

#### `server apis/config/db.js`
Thin Mongoose wrapper. `init(uri)` calls `mongoose.connect`. Re-exports `mongoose` so models register against the default connection.

#### `server apis/middleware/auth.js`
- Verifies Firebase ID tokens **cryptographically** against Google's public JWKS using `jose@5`. No service-account key needed.
- Issuer must equal `https://securetoken.google.com/<PROJECT_ID>`; audience must equal `PROJECT_ID`. Defaults to `carify-1a63a` (override via `FIREBASE_PROJECT_ID`).
- `ADMIN_EMAILS = new Set(env.ADMIN_EMAILS.split(','))` (default `'admin@carify.com,admin@admin.com'`).
- `requireAuth({ requireAdmin, requireRole })`:
  - Pulls `Bearer <token>` from `Authorization`; 401 if missing.
  - Verifies signature; 401 if invalid.
  - Attaches `req.user = { uid, email, emailVerified, admin }` where `admin = ADMIN_EMAILS.has(email) || payload.admin === true` (Admin SDK custom claim).
  - If `requireAdmin && !admin` → 403.
  - If `requireRole && !admin` → looks up the caller's `usermodel` row and 403s when `u.type !== requireRole`.

### Migrations

#### `server apis/migrations/runner.js`
On boot, applies every `./files/*.js` exactly once in lexical order. Applied filenames are recorded in the `_migrations` collection. Each migration file exports `module.exports = async function up(db) { ... }` where `db` is the Mongoose-connected raw MongoDB driver handle. A failed migration **halts boot** — a half-applied schema is worse than a hard stop.

#### `server apis/migrations/files/2026-05-15-drop-deviceid.js`
Unsets the legacy `deviceid` field from every user document. Idempotent.

### Models (Mongoose)

| Model | Collection | Notable fields |
|---|---|---|
| `user.modal.js` | `users` | `firebaseUid` (unique, indexed), `email` (lowercase, indexed), `name`, `number`, `img`, `type` (default `'Buyer Type'`; whitelisted to `Buyer Type` / `Seller Type` server-side). `toSafeJSON()` strips `__v`. |
| `car.modal.js` | `carschemas` ⚠️ | `title`, `des`, `img` (array), `price`, **`milage`** (sic), `city`, `year`, `brand`, `register`, `color`, `engine`, `enginecapacity`, `transmission`, `assembly`, `status` (`'true'` / `'false'` / `'sold'` / `'reject'`), `uid`. |
| `product.modal.js` | `productschemas` ⚠️ | `title`, `des`, `img`, `price`, `status`, `uid`. |
| `cart.modal.js` | `cartschemas` | `uid`, `pid`, `quantity`, `type`, `isbook` (`'true'` = checked-out order, `'false'` = active cart). |
| `chat.modal.js` | `chats` | `uid` (initiator), `did` (other party), `c` (array of message objects `{ body, sendby, date }`), `date`. |
| `reminder.modal.js` | `reminders` | `title`, `des`, `date`, `uid` (indexed), `freq`. |

### Routers (all paths gated by `requireAuth` unless noted)

`GET /healthz` is the *only* public route (mounted in `index.js`, not a router). Everything below requires a Firebase Bearer token.

#### `server apis/routers/user.route.js` — identity + profile
| Method | Path | Auth | Body | Purpose |
|---|---|---|---|---|
| POST | `/register` | user | `{name, number, img, type}` | Idempotent. `firebaseUid` + `email` come from the token. **`type` is whitelisted** to `Buyer Type` / `Seller Type` server-side. |
| GET | `/me` | user | — | Returns the caller's profile + `admin` flag. Auto-creates a placeholder `name: 'Admin', type: 'Buyer Type'` if the caller is an admin (per `ADMIN_EMAILS`) but has no profile. 404 with `'profile not found'` otherwise. |
| POST | `/findone` | user | `{uid?}` OR `{email?}` | Lookup by Firebase UID (preferred) or email. |
| POST | `/allusers` | **admin** | — | Returns every user profile. |
| POST | `/deleteusers` | **admin** | `{id}` | Deletes a user document. Does NOT delete the Firebase auth record. |

#### `server apis/routers/car.route.js` — cars
| Method | Path | Auth | Body | Purpose |
|---|---|---|---|---|
| POST | `/registercar` | user | car fields | Creates a car owned by `req.user.uid`. `status` defaults to `'false'` (pending). |
| POST | `/allcar` | user | `{uid?, status?, brand?, city?, page?, limit?}` | **Paginated** + filtered list. Empty body = first 100 (limit capped at 200). Returns `{data, page, limit, total}`. |
| POST | `/statuschange` | user | `{id, status}` | Owner-or-admin only. |
| POST | `/deletecar` | user | `{id}` | Owner-or-admin only. |
| POST | `/findonecar` | user | `{id}` | Single car lookup. |

#### `server apis/routers/product.route.js` — products
| Method | Path | Auth | Body | Purpose |
|---|---|---|---|---|
| POST | `/registerproduct` | **Seller-or-admin** | `{title, des, img, price}` | Buyer → 403 `"Seller Type only"`. |
| POST | `/allproduct` | user | `{uid?, status?, page?, limit?}` | Paginated. |
| POST | `/statuschangeproduct` | user | `{id, status}` | Owner-or-admin only. |
| POST | `/deleteproduct` | user | `{id}` | Owner-or-admin only. |
| POST | `/findoneproduct` | user | `{id}` | Single product lookup. |

#### `server apis/routers/cart.route.js` — cart + orders
| Method | Path | Auth | Body | Purpose |
|---|---|---|---|---|
| POST | `/registercart` | user | `{pid, quantity, type}` | Add to caller's cart with `isbook='false'`. |
| POST | `/allcart` | user | — | Returns caller's cart. Admin sees everyone's. |
| POST | `/changecartproduct` | user | `{id, quantity}` | Owner-or-admin only. |
| POST | `/deletecart` | user | `{id}` | Owner-or-admin only. |
| POST | `/checkout` | user | — | Flips all of caller's active cart items to `isbook='true'`. |

#### `server apis/routers/chat.route.js` — chat
| Method | Path | Auth | Body | Purpose |
|---|---|---|---|---|
| POST | `/registerchat` | user | `{did}` | Open or reuse a 1:1 chat. |
| POST | `/allchatbyid` | user | `{id}` | Single chat thread. 403 if caller is neither party and not admin. |
| POST | `/allchatbydid` | user | — | Every chat the caller participates in. |
| POST | `/addchat` | user | `{id, data}` | Append message. `data.sendby` is forced to the caller's uid. |

### Recovering chat data after an account is deleted

Deleting a Firebase account does **not** delete its Mongo profile, and recreating the account mints a **new** `firebaseUid`. Because `email` is not unique in `user.modal.js`, that leaves **two profiles for one email** — and since the support chat resolves the admin with `POST /findone {email}`, an unsorted lookup can return the **dead** row. Users then chat to a uid nobody authenticates as, and the admin never sees the messages. Normal user↔user chats are unaffected, because they take the uid straight from the listing rather than looking it up by email.

Guarded in three places now:

- `GET /me` re-keys an existing same-email profile onto the new uid instead of inserting a duplicate.
- `POST /findone` by email returns the **most recently active** profile.
- `npm run repair:chats` fixes databases already damaged — it is **dry-run by default**:

```
npm run repair:chats         REM report what is wrong; changes nothing
npm run repair:chats:apply   REM merge duplicate profiles, re-point orphaned
                             REM chats, merge duplicate threads
```

Re-pointing orphaned chats makes previously-invisible conversations readable again, so run it once after any account deletion.

### Reminder emails

When a reminder's date arrives, the owner gets an email.

- `services/mailer.js` — SMTP transport, entirely env-driven (`SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM`, `SMTP_SECURE`). See `server apis/.env.example`.
- `services/reminder-mailer.js` — sweeps for due reminders every `REMINDER_SWEEP_INTERVAL_MIN` minutes (default 60), starting once at boot so a reminder that came due while the server was down still fires.

> **Firebase cannot send these.** The password-reset / verify-email messages come from Firebase Auth's own hosted mailer, which is restricted to its own auth templates — there is no API (not even in the Admin SDK) to push an arbitrary message through it. Application mail needs its own SMTP transport, which is what `mailer.js` is.

**Behaviour**

- Due when `date <= today`. `date` is date-only (`YYYY-MM-DD`), written by the Flutter picker.
- `freq` is the recurrence **in days** (the add form says "Enter Frequency in days"). After a send the date rolls forward by whole `freq` periods until it is in the future — so a long-missed reminder fires *once*, not once per missed occurrence. Empty / `0` / non-numeric means one-shot.
- `lastNotifiedFor` (on the reminder) records the due date already mailed about, so the hourly sweep can't re-send the same one all day. Absent on legacy rows — no migration needed.
- A send is only recorded **after** the transport confirms it, so a transient SMTP failure retries next sweep instead of being silently lost.
- With SMTP unset the mailer reports `DISABLED`, the sweep is not scheduled, and nothing is sent — it never pretends to have delivered.

**Commands** (from `server apis/`)

```
npm run mail:verify         REM check the SMTP credentials authenticate
npm run reminders:dry-run   REM list what would be mailed; writes nothing
npm run reminders:sweep     REM run one real sweep (refuses if mail is disabled)
```

#### `server apis/routers/reminder.route.js` — maintenance reminders
| Method | Path | Auth | Body | Purpose |
|---|---|---|---|---|
| POST | `/registerreminder` | user | `{title, des, date, freq}` | Owned by caller. |
| POST | `/allreminder` | user | `{uid?}` | Caller's reminders by default; admins may pass `uid` to query someone else's. |
| POST | `/updateremdate` | user | `{id, date}` | Owner-or-admin only. |
| POST | `/deletereminder` | user | `{id}` | Owner-or-admin only. |

---

## Package versions

### Flutter (`pubspec.yaml`)
```yaml
stacked: ^3.4.4
stacked_services: ^1.6.0
flex_color_scheme: ^8.0.0
google_fonts: ^8.1.0
flutter_animate: ^4.5.2
cached_network_image: ^3.4.1
responsive_builder: ^0.7.1
iconsax: ^0.0.8
email_validator: ^3.0.0
flutter_svg: ^2.1.0
firebase_core: ^3.13.0
firebase_auth: ^5.5.3
outline_search_bar: ^2.3.0
carousel_slider: ^5.0.0
cloudinary_public: ^0.23.1
shared_preferences: ^2.3.0
image_picker: ^1.1.0
```

Dev deps: `build_runner ^2.4.15`, `flutter_test (sdk)`, `flutter_lints ^5.0.0`, `mockito ^5.4.2`, `stacked_generator ^1.6.1`.

### Backend (`server apis/package.json`)
```json
{
  "express": "^4.18.2",
  "mongoose": "^7.5.4",
  "jose": "^5.9.6",
  "helmet": "^8.1.0",
  "express-rate-limit": "^8.5.2",
  "mongodb-memory-server": "^10.1.4",
  "body-parser": "^1.20.2",
  "cors": "^2.8.5",
  "nodemon": "^3.0.1",
  "range-parser": "^1.2.1"
}
```

Dev deps: `jest@^30`, `supertest@^7`.

---

## Where to start when debugging

| Symptom | First place to look |
|---|---|
| White screen on load | Hard-reload (`Ctrl+Shift+R`) — the old service-worker may still be cached. Splash fallback fires after 20 s anyway. Check the browser console for `[boot] ...` lines and any `window.error:` payload from `web/index.html`. |
| Tab title shows generic / favicon is wrong | The browser cached the old icon; one hard reload settles it permanently. The favicon file on disk is `web/favicon.png` (rebuilt into `build/web/favicon.png` by `flutter build web`). |
| FE shows "Please verify your email before login" | The account isn't `admin@carify.com` *and* its `emailVerified` is `false`. Use the admin account or verify the email via the Firebase-sent link. |
| FE shows "Profile missing — please sign up first" | `/me` returned 404. Either signup wasn't completed or the DB was wiped — sign up again (`/signup-view`). The admin's profile auto-creates on first `/me`. |
| Backend won't start | Check Node version (20+), port 3000 free, `mongod` is up on 27017. `.run-logs/backend.err.log` has the stack. Look for "migrations: ✗" lines — a failed migration halts boot. |
| `mongod` won't start | Check `C:\Users\Vuka\dev\mongodb-data` exists. Run `mongod` once by hand to see the real error — the launcher hides its window. |
| `Too many requests — slow down` | You hit the rate limit. Bump `RATE_LIMIT_GENERAL_MAX` / `RATE_LIMIT_WRITE_MAX` or set `RATE_LIMIT_DISABLED=1` for trusted-network dev. |
| Admin login lands on a Buyer view | Confirm the email is in `ADMIN_EMAILS` (CSV, case-insensitive), restart backend after changing env. |
| Tunnel URL doesn't print | Check `.run-logs` for cloudflared errors. The free quick-tunnel sometimes 502s briefly — Ctrl+C and rerun `run.cmd`. |
| Login worked yesterday, fails today after a rebuild | Browser is holding the previous Flutter service worker. Hard-reload (`Ctrl+Shift+R`) or DevTools → Application → Service Workers → Unregister. |

---
