# Cricket Turf Manager

A cross-platform app for a friend group that plays cricket regularly at the same turf(s): match creation, tap-only ball-by-ball live scoring, turf-cost splitting, friendly betting, player statistics/leaderboards, reports, and notifications.

## Repo layout

```
cricket-turf/
├── mobile/        # Flutter app (Android & iOS) — players, umpires, admins
├── web-admin/     # React + TypeScript admin web dashboard
├── firebase/      # Firestore/Storage rules, indexes, Cloud Functions (TypeScript)
├── shared/        # firestore-schema.md — canonical schema all three codebases follow
└── docs/          # firebase-setup.md — manual Firebase console setup steps
```

## Getting started

1. Read `docs/firebase-setup.md` and complete the manual Firebase console steps (create project, enable Auth/Firestore/Storage, download config files). This cannot be automated on your behalf.
2. `cd mobile && flutter pub get && flutter test` — run the mobile app's test suite.
3. `cd web-admin && npm install && npm run dev` — run the admin dashboard locally.
4. `cd firebase/functions && npm install` — install Cloud Functions dependencies.

See `shared/firestore-schema.md` for the full data model, and each subdirectory's own notes for architecture details.

## Tech stack

- **Mobile:** Flutter, Riverpod, go_router, Material 3, Firestore offline persistence.
- **Backend:** Firebase Auth (email/password), Cloud Firestore, Firebase Storage, Firebase Cloud Messaging, Cloud Functions (TypeScript).
- **Web admin:** Vite, React 18, TypeScript, MUI, TanStack Query, Recharts.
