# Firestore Schema — Canonical Reference

This is the single source of truth for Firestore collection shapes. The Flutter app's `domain/entities`, the web admin's `src/types/firestore.ts`, and Cloud Functions' TypeScript types must all be kept in sync with this document by hand — there is no shared codegen pipeline.

**Conventions**
- All timestamps are Firestore `Timestamp`.
- Money amounts are stored as integer paise/cents-free rupee amounts (plain numbers, e.g. `500` = ₹500) — no floating point money math.
- Bowling/overs are always stored as an integer ball count (`ballsBowled`), never a float "overs" field (`4.3` overs is not `4.3` as a decimal — it's 4 overs + 3 balls). Overs-for-display are derived: `overs = ballsBowled ~/ 6`, `ballInOver = ballsBowled % 6`.
- Fields marked **[Function-only]** are written exclusively by Cloud Functions (Admin SDK) — Firestore security rules forbid client writes to these fields/collections.
- Fields marked **[client-write: role]** indicate which role(s) may write that field/collection directly from the app.

---

## `players/{playerId}`

Doc ID = Firebase Auth UID.

| Field | Type | Notes |
|---|---|---|
| `name` | string | |
| `nickname` | string | |
| `mobileNumber` | string | |
| `photoUrl` | string \| null | Firebase Storage download URL |
| `role` | `"admin" \| "umpire" \| "player"` | Display/query convenience only — **authorization always uses the Auth custom claim**, never this field |
| `isActive` | boolean | |
| `createdAt` | Timestamp | |
| `stats.totalMatches` | number | **[Function-only]** |
| `stats.matchesWon` | number | **[Function-only]** |
| `stats.matchesLost` | number | **[Function-only]** |
| `stats.runs` | number | **[Function-only]** |
| `stats.ballsFaced` | number | **[Function-only]** |
| `stats.strikeRate` | number | **[Function-only]** derived = `runs*100/ballsFaced` |
| `stats.fours` | number | **[Function-only]** |
| `stats.sixes` | number | **[Function-only]** |
| `stats.ducks` | number | **[Function-only]** |
| `stats.timesOut` | number | **[Function-only]** dismissals excluding retired-hurt — denominator for `average` |
| `stats.average` | number | **[Function-only]** derived = `runs/timesOut` (equals `runs` if never dismissed) |
| `stats.highestScore` | number | **[Function-only]** |
| `stats.wickets` | number | **[Function-only]** |
| `stats.ballsBowled` | number | **[Function-only]** authoritative bowling-overs source |
| `stats.runsConceded` | number | **[Function-only]** |
| `stats.economy` | number | **[Function-only]** derived = `runsConceded/(ballsBowled/6)` |
| `stats.catches` | number | **[Function-only]** |
| `stats.runOuts` | number | **[Function-only]** |
| `stats.playerOfMatchCount` | number | **[Function-only]** |
| `turf.totalDue` | number | **[Function-only]** |
| `turf.totalPaid` | number | **[Function-only]** |
| `turf.pendingAmount` | number | **[Function-only]** = `totalDue - totalPaid` |
| `fcmTokens` | string[] | **[client-write: self]** appended on login, pruned by Function on invalid-token send errors |

Self-editable fields (client-write by the player themselves): `name`, `nickname`, `photoUrl`, `mobileNumber`, `fcmTokens`. Everything else admin- or Function-only.

---

## `teams/{teamId}`

Match-scoped roster (Team A / Team B for one specific match, not a persistent club team).

| Field | Type | Notes |
|---|---|---|
| `matchId` | string | |
| `name` | string | e.g. "Team A" or custom name |
| `side` | `"A" \| "B"` | |
| `playerIds` | string[] | |
| `captainId` | string | |
| `viceCaptainId` | string | |
| `wicketKeeperId` | string | |

**[client-write: admin]**

---

## `matches/{matchId}`

| Field | Type | Notes |
|---|---|---|
| `name` | string | |
| `date` | Timestamp | |
| `venue` | string | |
| `turfId` | string | ref → `turf/{turfId}` |
| `overs` | number | overs per innings |
| `teamAId` / `teamBId` | string | ref → `teams/{teamId}` |
| `playerIds` | string[] | union of all players playing, used for turf split |
| `umpireId` | string | |
| `status` | `"scheduled" \| "toss_pending" \| "live" \| "innings_break" \| "paused" \| "completed" \| "abandoned"` | `paused`: web-admin only so far (mobile doesn't set/expect it yet; its `MatchStatus.fromValue` falls back to `scheduled` for unrecognized wire values, so it won't crash, just mislabel) — auto-set by useLiveScoring's client-side watchdog when a match has been `live` for over an hour. Only admin may write `status` away from `paused` (see firestore.rules), i.e. the umpire cannot self-resume. |
| `toss` | `{ winnerTeamId, decision: "bat"\|"bowl" } \| null` | |
| `battingFirstTeamId` | string \| null | |
| `currentInningsNo` | `1 \| 2 \| null` | |
| `liveStartedAt` | Timestamp \| null | set when `status` first becomes `live` (recordToss), reset on every admin restart of a paused match — the baseline useLiveScoring's hour watchdog checks elapsed time against. |
| `result.winnerTeamId` | string \| null | **[Function-only]** |
| `result.margin` | string | **[Function-only]** e.g. "won by 24 runs" |
| `result.playerOfMatchId` | string \| null | **[Function-only]** |
| `turfHoursPlayed` | number \| null | admin-entered on match close |
| `turfCostTotal` | number \| null | **[Function-only]** = `turfHoursPlayed * turf.ratePerHour` |
| `pendingMvpPlayerId` | string \| null | umpire-entered on match close, in the same write as `status: 'completed'`. Transient — `completeMatch` reads it once to populate `result.playerOfMatchId` and increment that player's `stats.playerOfMatchCount`. Never written directly to `result` itself, since a partial `result` write before the Function computes winner/margin would make `result` non-null and skip that computation (see `firebase/functions/src/lib/matchCompletion.ts`'s `MatchDoc` doc comment). |
| `createdAt` | Timestamp | |
| `createdBy` | string | admin uid |

**[client-write: admin (create/most fields), umpire (status/toss/currentInningsNo for their assigned match only)]**

---

## `innings/{inningsId}`

Doc ID convention: `${matchId}_1`, `${matchId}_2`.

| Field | Type | Notes |
|---|---|---|
| `matchId` | string | |
| `inningsNo` | `1 \| 2` | |
| `battingTeamId` / `bowlingTeamId` | string | |
| `runs` | number | **[Function-only, authoritative]** recomputed by `onBallWrite` |
| `wickets` | number | **[Function-only]** |
| `legalBallsBowled` | number | **[Function-only]** |
| `extras.wides` / `.noBalls` / `.byes` / `.legByes` | number | **[Function-only]** |
| `currentRunRate` | number | **[Function-only]** |
| `target` | number \| null | **[Function-only]** 2nd innings only = 1st innings runs + 1 |
| `requiredRuns` | number \| null | **[Function-only]** |
| `requiredRunRate` | number \| null | **[Function-only]** |
| `ballsRemaining` | number \| null | **[Function-only]** |
| `currentBatsmen.strikerId` / `.nonStrikerId` | string \| null | client-updated live (umpire) for UI convenience, reconciled by Function |
| `currentBowlerId` | string \| null | client-updated live (umpire) |
| `status` | `"in_progress" \| "completed"` | |
| `completedAt` | Timestamp \| null | |

Note: client (Flutter) also computes a local live view of these same numbers instantly from the `balls` it just wrote (for zero-latency UI); the `innings` doc fields above are the cross-client authoritative values other viewers (web admin, other players' phones) read.

---

## `balls/{ballId}`

**This is the collection that encodes the custom wide/no-ball scoring rules.**

Doc ID convention: `${inningsId}_${overNumber}_${ballInOverSeq}_${rebowlSeq}` — deterministic so offline-queued retries are idempotent (`.doc(id).set()`, never `.add()`).

| Field | Type | Notes |
|---|---|---|
| `matchId` / `inningsId` | string | |
| `overNumber` | number | 0-based over index |
| `ballInOverSeq` | number | 1–6, the legal ball slot this delivery counts toward (or attempts to) |
| `rebowlSeq` | number | 0 = first attempt at this slot; increments each time the slot is re-bowled after a wide/no-ball |
| `displaySequence` | number | monotonically increasing across the whole innings — this (not overNumber/ballInOverSeq) is what the ball-by-ball timeline UI sorts and numbers by |
| `strikerId` / `nonStrikerId` / `bowlerId` | string | |
| `outcome` | `"dot" \| "runs" \| "wide" \| "no_ball" \| "bye" \| "leg_bye" \| "wicket"` | |
| `runsOffBat` | number | 0–6, credited to the batter |
| `extraRuns` | number | wide/bye/leg-bye extra runs — **never** the automatic no-ball run (see below) |
| `totalRuns` | number | `runsOffBat + extraRuns`, except `no_ball` which is always `0` (custom rule) |
| `isLegalDelivery` | boolean | `false` for `wide` and `no_ball` only — this single flag drives "does this ball advance the over slot" |
| `dismissal.type` | `"bowled"\|"caught"\|"lbw"\|"run_out"\|"stumped"\|"hit_wicket"\|"retired_hurt"` | |
| `dismissal.playerOutId` | string | |
| `dismissal.fielderId` | string \| null | catcher/thrower |
| `dismissal.newBatsmanId` | string \| null | |
| `timestamp` | Timestamp | |
| `recordedBy` | string | umpire uid |

### Custom no-ball / wide rule — exact semantics

- **Wide:** `isLegalDelivery=false`, `extraRuns=1`, `totalRuns=1`. The ball slot (`overNumber`, `ballInOverSeq`) does **not** advance — the next delivery reuses the same slot with `rebowlSeq+1`.
- **No ball:** `isLegalDelivery=false`, `extraRuns=0`, `totalRuns=0` — **no automatic run is awarded** (deliberate deviation from standard cricket rules, per explicit product requirement). The slot does not advance. The very next delivery is a **separate, normally-scored `balls` document** at the same slot with `rebowlSeq+1` — it is scored exactly like any other delivery (including the possibility of itself being a wide, another no ball, a boundary, or a wicket).
- Querying `balls` where `(inningsId, overNumber, ballInOverSeq)` match, ordered by `rebowlSeq`, reconstructs the full sequence of attempts at one ball slot. The ball-by-ball timeline UI instead orders/labels by `displaySequence` and displays each delivery's `overNumber.ballInOverSeq` label (so a wide followed by its re-bowled delivery both show as e.g. "0.4" in the timeline, matching how umpires actually narrate an over).

**[client-write: umpire assigned to the match, or admin; create-only in practice — no edits after the over completes]**

---

## `turf/{turfId}`

| Field | Type | Notes |
|---|---|---|
| `name` | string | supports multi-turf |
| `address` | string \| null | |
| `ratePerHour` | number | default `500`, admin-editable per turf |
| `createdAt` | Timestamp | |

**[client-write: admin]**

---

## `payments/{paymentId}`

One doc per player per match, created by the turf cost-split Function on match close.

| Field | Type | Notes |
|---|---|---|
| `playerId` / `matchId` / `turfId` | string | |
| `amount` | number | `turfCostTotal / match.playerIds.length` |
| `status` | `"pending" \| "paid"` | |
| `paidAt` | Timestamp \| null | |
| `markedPaidBy` | string \| null | admin uid |
| `createdAt` | Timestamp | |

**[Function-only: create]** — admin may only update `status`/`paidAt`/`markedPaidBy` (mark-paid flow), never `amount`.

---

## `matchPlayerStats/{matchId}_{playerId}` (internal, Function-only)

Not one of the ten top-level collections named in the product spec — an implementation-detail collection Cloud Functions maintain so monthly/yearly leaderboards can be computed without scanning every match's balls on every request. `players/{id}.stats` is career-cumulative (correct for "overall" leaderboards); this collection is the per-match breakdown that period-scoped queries filter by `matchDate`.

| Field | Type | Notes |
|---|---|---|
| `matchId` / `playerId` | string | |
| `matchDate` | Timestamp | copied from `matches/{id}.date` for range queries |
| `runs` / `ballsFaced` / `fours` / `sixes` | number | this match only |
| `wickets` / `ballsBowled` / `runsConceded` | number | this match only |
| `won` | boolean | |
| `wasMvp` | boolean | this match's `result.playerOfMatchId == playerId` |
| `timesOut` | number | 0 or 1 — dismissed this match (excl. retired hurt) |

**[Function-only, entire collection]**

---

## `bets/{betId}`

| Field | Type | Notes |
|---|---|---|
| `matchId` | string | |
| `amountPerPlayer` | number | stake each participant puts in |
| `participants[]` | `{ playerId, teamPicked: "A"\|"B" }` | |
| `participantIds[]` | string[] | denormalized copy of `participants[].playerId`, written alongside `participants` at creation time — exists solely so a player's own device can query "bets I'm part of" via `array-contains`, since Firestore can't query inside an array of maps |
| `status` | `"open" \| "settled"` | |
| `settlement.winningTeamId` | string | **[Function-only]** |
| `settlement.winners` / `.losers` | string[] (playerIds) | **[Function-only]** |
| `settlement.payoutPerWinner` | number | **[Function-only]** = `(losers.length * amountPerPlayer) / winners.length` |
| `settlement.perPlayerStatus[]` | `{ playerId, direction: "receive"\|"pay", amount, status: "pending"\|"paid" }` | **[Function-only]** |
| `createdAt` / `createdBy` | Timestamp / string | admin |

**[client-write: admin for creation/participants; settlement always Function-written]**

---

## `statistics/{docId}`

Precomputed leaderboard snapshots. `docId` = period key: `"overall"`, `"2026"` (yearly), `"2026-07"` (monthly), `"2026-W31"` (weekly, ISO week).

| Field | Type | Notes |
|---|---|---|
| `period` | `"overall" \| "yearly" \| "monthly" \| "weekly"` | |
| `periodKey` | string | |
| `mostRuns` / `mostWickets` / `mostSixes` / `mostFours` | `{playerId, value}[]` (top 10 desc) | **[Function-only]** |
| `mostWins` / `mostMvp` | `{playerId, value}[]` | **[Function-only]** |
| `bestStrikeRate` / `bestEconomy` / `highestAverage` | `{playerId, value}[]` | **[Function-only]** min-balls/min-overs qualifier applied server-side (overall doc only — period docs don't have enough volume to make the qualifier meaningful, so they rank unqualified) |
| `mostTurfPaid` / `pendingTurfAmount` | `{playerId, value}[]` | **[Function-only]** overall doc only — turf dues aren't period-scoped in a meaningful way (a payment belongs to whichever match created it, not "this week's" balance) |
| `orangeCap` | `{playerId, runs}` | **[Function-only]** current period leader |
| `purpleCap` | `{playerId, wickets}` | **[Function-only]** |
| `highestTeamScore` / `lowestTeamScore` | `{matchId, teamId, runs}` | **[Function-only]** overall doc only |
| `highestSuccessfulChase` | `{matchId, runs}` | **[Function-only]** overall doc only |
| `bestBowlingFigures` | `{matchId, playerId, wickets, runs}` | **[Function-only]** overall doc only |
| `turfPaidTotal` / `turfPendingTotal` | number | **[Function-only]** overall doc only |
| `computedAt` | Timestamp | |

**[Function-only, entire collection]**

---

## `notifications/{notificationId}`

| Field | Type | Notes |
|---|---|---|
| `type` | `"match_created"\|"match_starting"\|"live_score_update"\|"match_finished"\|"turf_payment_pending"\|"bet_settlement_pending"` | |
| `title` / `body` | string | |
| `matchId` | string \| null | |
| `targetPlayerIds` | string[] \| null | `null` = broadcast to all |
| `createdAt` | Timestamp | |
| `data` | map | deep-link payload (route + args) |

**[Function-only, entire collection]** — the in-app doc is the source of truth/inbox; FCM push is best-effort fan-out to `players/{id}.fcmTokens`.

---

## Authorization model summary

Role is read from the Firebase Auth **custom claim** `role` (`admin`/`umpire`/`player`), set server-side only by the `setUserRole` callable Cloud Function (admin-only) or the one-time first-admin bootstrap script. The `players/{id}.role` field is a denormalized copy for display/query convenience and must never be trusted for authorization decisions in rules, Functions, or client gating logic.

General rule of thumb: players can read everything (transparency within the friend group) but write almost nothing; the umpire gets scoped write access only to the match they are currently assigned to; the admin has full write access to configuration/roster/scheduling collections; anything touching money or derived aggregates is Cloud-Functions-only.
