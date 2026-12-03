# CLAUDE.md

Guidance for Claude Code when working in this repository.

> **Canonical agent guide:** [AGENTS.md](AGENTS.md) is the authoritative, detailed
> agent playbook (originally maintained for Codex). Read it before non-trivial work.
> This file is a Claude Code entry point plus the deltas that differ between agents.
> `.github/copilot-instructions.md` holds the same conventions for Copilot.
> When conventions change, update AGENTS.md first and keep this file thin.

## Branch: `revision/prod-dev-revision-sms` (never merged into `main`)

This branch is the build for **lower Android versions (Android 11 and below)**. It adds a
patched copy of `another_telephony` under `packages/another_telephony/` (wired in via
`dependency_overrides` in `pubspec.yaml`) because the pub.dev package throws
"Error getting SmsManager" on API ≤ 30.

- **Do not merge this branch into `main`** and do not open a PR from it to `main`.
- Flow is one way: merge `main` **into** this branch to pick up new work, then release it
  as a pre-release tag `v<version>+sms` (the `+` suffix makes CI publish a pre-release
  that is not marked Latest).
- Keep the `dependency_overrides` block and `packages/another_telephony/` when resolving
  merge conflicts here.

## What this project is

`mdmpi_mobile_app` — a multi-department Flutter app (Logistics, Collection, Service,
InHouse) using **GetX** for state management, DI, and routing. Targets **Android and
Windows desktop** — every change must work on both unless stated otherwise.

## Commands

```powershell
flutter pub get        # restore deps
flutter analyze        # static analysis (must pass before submitting)
flutter test           # unit/widget tests (test/*_test.dart)
flutter run            # local dev run
dart run bin/generate_module_qa.dart --name "Name" --area Logistics --routes "/route"
dart run bin/inspect_db_images.dart
```

Shell is PowerShell — chain commands with `;`, not `&&`.

## Architecture in one paragraph

DI lives in `lib/bindings/app/general_bindings.dart` (registration **order matters**;
Firestore-backed repos are wrapped in a `Firebase.apps.isNotEmpty` guard so desktop
works without FlutterFire). Early platform bootstrap is in `lib/main.dart` +
`lib/base/utils/platform_init.dart` (sqflite FFI on desktop, conditional Firebase
init). Navigation is named routes: `BRoutes` / `AppRoutes.pages` under
`lib/base/utils/routes/`, with department-based post-auth routing in
`lib/app_router.dart`. Local persistence is SQLite via `lib/data/local/`
(`database_helper.dart`, `db_schema.dart`, domain DAOs under `dao/`). Feature code is
under `lib/features/<domain>/` (controllers, screens, helpers); repositories under
`lib/data/repositories/<context>/`.

## Non-negotiable conventions

- New feature order: Model → DTO/Mapper → Repository → Service → Controller →
  Binding (in `GeneralBindings`) → UI → Route (`BRoutes` + `AppRoutes.pages`).
- Register with `Get.lazyPut(..., fenix: true)`; resolve with `Get.find()`. Never
  instantiate repositories inside controllers. Never move/rename `GeneralBindings`.
- No `print()` — use `logDebug()` (`lib/base/utils/logger.dart`) or `BloggerHelper`.
- Async operations return `Result<T>` (`lib/base/utils/result.dart`), not raw throws.
- No business logic in widget `build`; wrap minimal subtrees in `Obx`.
- Utility classes use the `B` prefix (`BRoutes`, `BFormatter`, `BHttpHelper`).
- Files snake_case, classes PascalCase.
- Bottom-anchored widgets (Android is edge-to-edge): pad for the navigation bar with
  `SafeArea(top: false)` / `BDevicesUtils.systemBottomInset` **once**, at the outermost
  bottom widget — never around a whole `Scaffold`; keyboard via `viewInsets` once
  (`Scaffold` already does it for `bottomNavigationBar`); never gate one on the other
  (`viewInsets.bottom > 0` is the keyboard, not "gesture navigation" — a test fails on it).

## API routing boundary (do not break)

- `/api4/*` → sibling `MDMPI.App` ASP.NET backend (production-testing only).
  Debug-only local overrides: `API4_URL_WINDOWS` / `API4_URL_ANDROID`.
- `/api2/*` and everything else → live production backend (`API_URL`).
- Never redirect non-`/api4` traffic to `MDMPI.App`. See README "API Environments".
- `/api3/*` is retired — it served incomplete records (`cntmst` without `CNTSTS`) and
  502'd for long stretches. Nothing calls it; do not add new `/api3/*` calls.

## Secrets

`.env` (from `.env.example`) is git-ignored and loaded in `main.dart`. Never commit
or hardcode keys in source; read them from `.env`.

## Developer-only tools (keep out of production UI)

Local Storage Data Viewer (`/local-storage-viewer`) and Signature Outbox
(`/signature-outbox`) — debug tools under Settings > Developer Tools.

## Claude Code specifics (deltas from AGENTS.md)

AGENTS.md references Codex-style `run_subagent` with agents named `Plan` and
`Search`. In Claude Code, use the **Agent tool**: the project agents `feature-planner`
and `repo-search` (`.claude/agents/`) are the equivalents; built-in `Plan` / `Explore`
also work. Everything else in AGENTS.md applies as written.

Modular config lives in `.claude/` (see `.claude/README.md`):

- `rules/` — path-scoped conventions, auto-loaded when matching files are touched
  (GetX/DI, data layer, API boundary, UI insets, routes, platform bootstrap, tests, docs).
- `agents/` — `repo-search`, `feature-planner`, `convention-reviewer`, `flutter-verifier`,
  `db-schema-auditor`, `release-scribe` (all read-only).
- `commands/` — `/check`, `/review`, `/new-feature`, `/new-route`, `/qa`, `/bump-version`,
  `/build-apk`, `/release-notes`, `/print-audit`, `/db`. None of them commit or push.

## What's new on every release

Every release also updates Settings → About. In the same change as the version bump, add
a `WhatsNewGroup` for the new `major.minor.patch` at the **top** of `BWhatsNew.groups` in
`lib/features/personalization/models/whats_new.dart`:

- One `WhatsNewItem` per change users will notice: a short `title`, a one- or two-sentence
  `detail`, and `area` set to `'Collection'` or `'Logistics'` (`null` when it is for everyone).
- Plain words for staff, no file names or code. Leave out internal-only changes (CI,
  refactors, tests).
- One group per version. `test/features/personalization/screens/settings/about_screen_test.dart`
  fails when the top group does not match the `pubspec.yaml` version.

## Release announcement

After both release builds are published (`v<version>` and `v<version>+sms`), the chat
announcement is exactly this, with the version filled in. No change list, cards or
patch notes:

```
📱 MDMPI App <version> is now released! @all,

✅ Nothing to set up — just update to the latest build.

Download: https://github.com/strugz/mdmpi_mobile_app/releases/tag/v<version> (download app-release.apk under Assets)
📲 Android 11 and below: https://github.com/strugz/mdmpi_mobile_app/releases/tag/v<version>%2Bsms (download app-release.apk under Assets)
📶 Please download it on the office Wi-Fi so it doesn't use your mobile data.
```

The `+sms` line points staff on Android 11 and below to the SMS build (see the
branch section above). `%2B` is the `+` in the tag, as GitHub writes it. Send it only
once both releases show `app-release.apk` under Assets.

### Issue note (second message, only when a release fixes a problem)

When a release fixes a problem staff ran into, or one that touched their work or data
(a collection lost, a delivery not saved, a wrong amount), send a short second message
right after the announcement. Never for ordinary features: those stay in What's New.
The announcement itself stays exactly as above.

- First line: who it is for and how soon, e.g. `📌 Collection team, please update today.`
  (`@all` when everyone is affected).
- What went wrong, as staff saw it, in plain words: two or three sentences.
- What the update fixes: two or three bullets (`•`), what they will see now.
- What to do: before updating (e.g. upload first) and if they were affected (e.g. record
  it again and tell the office).
- Under about 120 words. No file names, code, version internals, SI numbers, customer
  names or who made the mistake.

Example (1.1.126):

```
📌 Collection team, please update today.

We found a problem in the last version. In rare cases a collection showed as saved on the phone and was counted in Collected this Month, but it never went into Upload Data. It never reached the server, and after the next Download Bucket the invoice came back as unpaid.

In 1.1.126:
• A collection is saved together with its upload, so it can't go missing anymore.
• If the phone can't save it, you'll see "Not saved" with a Retry button. The invoice stays unpaid until it's saved.

Before you update: tap Upload All so nothing is left on the phone.
If an invoice you already collected shows as unpaid again, record it again, upload it, and let the office know.
```

## Reporting changes

Whenever a turn changes something (code, tests, docs, config, a commit), always end the
message with a **"What I changed"** section, the last thing in the message:

- What the user sees, before → after, in plain words (a small table works well).
- Each changed file as a link, with one line on what changed in it.
- What is not done: not committed, not pushed, not checked on a phone, or needing a
  server (MDMPI.App) deploy.

Do this without being asked, even when the change was small.

## Docs map

- Module docs index: `docs/README.md` (per-module docs under `docs/modules/`)
- QA checklists: `qa/` (generated via `bin/generate_module_qa.dart`)
- New docs go in `docs/` unless told otherwise.
