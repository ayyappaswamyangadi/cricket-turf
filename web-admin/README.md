# Cricket Turf Manager — Admin Dashboard

React + TypeScript + Vite SPA for admins: player/role management, multi-turf configuration (rate editing — the one turf CRUD capability the mobile app doesn't expose), turf payment tracking, bet oversight, and report generation (PDF/Excel export).

Sign-in is restricted to accounts holding the `admin` Firebase Auth custom claim (see `src/hooks/useAuth.tsx`) — the same account created via the mobile app's sign-up flow, promoted through the mobile "Manage players" screen or the `setUserRole` Cloud Function.

## Setup

1. Complete the manual Firebase console steps in `../docs/firebase-setup.md`, including registering this app as a **Web** app in Firebase Console.
2. Copy `.env.example` to `.env.local` and fill in the `firebaseConfig` values from that registration.
3. `npm install`
4. `npm run dev` — starts the Vite dev server.

## Scripts

- `npm run dev` — local dev server with HMR.
- `npm run build` — type-checks (`tsc -b`) then produces a production build in `dist/`.
- `npm run lint` — Oxlint.
- `npm run preview` — serves the production build locally.

## Structure

```
src/
├── firebase.ts              # Firebase app/auth/firestore/functions init
├── hooks/                   # useAuth, useCollection + one hook per collection
├── types/firestore.ts       # hand-mirrored from shared/firestore-schema.md
├── components/AppLayout.tsx # nav drawer shell, admin-only route guard
├── pages/                   # Dashboard, Matches, Players, Turf, Bets, Reports
└── lib/
    ├── pdf/                 # @react-pdf/renderer report rendering
    └── excel/               # exceljs .xlsx export
```

Deploy as static files to Firebase Hosting (`firebase deploy --only hosting`, once a `firebase.json` hosting target is configured) or any static host — this is a pure client-side SPA with no server component of its own.
