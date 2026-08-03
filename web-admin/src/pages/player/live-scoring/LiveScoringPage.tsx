import { useMemo, useState } from "react";
import { useNavigate, useParams } from "react-router-dom";
import {
  Alert,
  Box,
  Button,
  Card,
  CardContent,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  IconButton,
  MenuItem,
  Snackbar,
  Stack,
  TextField,
  Tooltip,
  Typography,
} from "@mui/material";
import SwapHorizIcon from "@mui/icons-material/SwapHoriz";
import SportsCricketOutlinedIcon from "@mui/icons-material/SportsCricketOutlined";
import AssignmentIndOutlinedIcon from "@mui/icons-material/AssignmentIndOutlined";
import { useLiveScoring, type OverCompleted } from "../../../hooks/useLiveScoring";
import { useCorrectDelivery } from "../../../hooks/useCorrectDelivery";
import { useTransferUmpire } from "../../../hooks/useTransferUmpire";
import { useRestartMatch } from "../../../hooks/useRestartMatch";
import { useAuth } from "../../../hooks/useAuth";
import { usePlayers } from "../../../hooks/usePlayers";
import { displayName, nameLookup } from "../../../lib/playerName";
import { battingScorecard, bowlingFigures } from "../../../lib/scoring/scorecardCalculator";
import type { EventInput } from "../../../lib/scoring/replayEngine";
import type { Delivery, Player } from "../../../types/firestore";
import OutcomeButtonGrid from "./OutcomeButtonGrid";
import WicketDialog, { type WicketDialogResult } from "./WicketDialog";
import RetireBatsmanDialog, { type RetireBatsmanDialogResult } from "./RetireBatsmanDialog";
import CurrentOverStrip from "./CurrentOverStrip";

/** Web port of mobile's live_scoring_screen.dart — same step machine
 * (openers -> [new bowler each over] -> scoring board -> innings
 * complete), same tap-only input surface. isInningsComplete is checked
 * first, before needsOpeners: when the last available batsman is out
 * with no replacement left, strikerId becomes null too, which would
 * otherwise be mistaken for "needs openers". */
export default function LiveScoringPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const navigate = useNavigate();
  const live = useLiveScoring(matchId);
  const { role } = useAuth();
  const { data: players } = usePlayers();
  const byId = useMemo(() => new Map(players.map((p) => [p.id, p])), [players]);
  const nameOf = nameLookup(players);

  if (live.loading || !matchId) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!live.match) {
    return <Typography>Match not found.</Typography>;
  }

  // Checked ahead of every other step (openers/new-bowler/scoring board):
  // once useLiveScoring's hour watchdog flips the match to `paused`, none
  // of those should be reachable until an admin restarts it.
  if (live.isPaused) {
    return <PausedStep matchId={matchId} isAdmin={role === "admin"} />;
  }

  if (live.status.isInningsComplete) {
    return <InningsCompleteStep live={live} nameOf={nameOf} navigate={navigate} />;
  }
  if (live.needsOpeners) {
    return <OpenersStep live={live} byId={byId} />;
  }
  if (live.needsNewBowler) {
    return <NewBowlerStep live={live} byId={byId} />;
  }
  return <ScoringBoard matchId={matchId} live={live} byId={byId} />;
}

type LiveScoring = ReturnType<typeof useLiveScoring>;

/** Blocks all scoring once useLiveScoring's watchdog pauses a match for
 * running over an hour — only an admin sees a way out (firestore.rules
 * backs this up: only admin may write `status` away from `paused`). */
function PausedStep({ matchId, isAdmin }: { matchId: string; isAdmin: boolean }) {
  const restartMatch = useRestartMatch();
  const [restarting, setRestarting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleRestart = async () => {
    setRestarting(true);
    setError(null);
    try {
      await restartMatch(matchId);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to restart the match.");
    } finally {
      setRestarting(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 480, mx: "auto", display: "flex", flexDirection: "column", gap: 2 }}>
      <Typography variant="h5">Match paused</Typography>
      <Alert severity="error">
        This match has been running for over an hour and has been paused. Ask admin to restart the match.
      </Alert>
      {error && <Alert severity="error">{error}</Alert>}
      {isAdmin && (
        <Button variant="contained" size="large" disabled={restarting} onClick={handleRestart}>
          {restarting ? <CircularProgress size={20} /> : "Restart match"}
        </Button>
      )}
    </Box>
  );
}

function OpenersStep({ live, byId }: { live: LiveScoring; byId: Map<string, Player> }) {
  const [striker, setStriker] = useState("");
  const [nonStriker, setNonStriker] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const battingPlayers = live.battingPlayerIds.map((id) => byId.get(id)).filter((p): p is Player => !!p);

  const confirm = async () => {
    if (!striker || !nonStriker) return;
    setSubmitting(true);
    setError(null);
    try {
      await live.actions.setOpeners(striker, nonStriker);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to confirm openers.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 480, mx: "auto", display: "flex", flexDirection: "column", gap: 2 }}>
      <Typography variant="h5">Opening batsmen</Typography>
      {error && <Alert severity="error">{error}</Alert>}
      <TextField select label="On strike" value={striker} onChange={(e) => setStriker(e.target.value)}>
        {battingPlayers
          .filter((p) => p.id !== nonStriker)
          .map((p) => (
            <MenuItem key={p.id} value={p.id}>
              {displayName(p)}
            </MenuItem>
          ))}
      </TextField>
      <TextField select label="Non-striker" value={nonStriker} onChange={(e) => setNonStriker(e.target.value)}>
        {battingPlayers
          .filter((p) => p.id !== striker)
          .map((p) => (
            <MenuItem key={p.id} value={p.id}>
              {displayName(p)}
            </MenuItem>
          ))}
      </TextField>
      <Button variant="contained" size="large" disabled={!striker || !nonStriker || submitting} onClick={confirm}>
        {submitting ? <CircularProgress size={20} /> : "Confirm openers"}
      </Button>
    </Box>
  );
}

function NewBowlerStep({ live, byId }: { live: LiveScoring; byId: Map<string, Player> }) {
  const [bowler, setBowler] = useState("");
  const [submitting, setSubmitting] = useState(false);

  const bowlingPlayers = live.bowlingPlayerIds.map((id) => byId.get(id)).filter((p): p is Player => !!p);

  const confirm = async () => {
    if (!bowler) return;
    setSubmitting(true);
    try {
      await live.actions.setBowler(bowler);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 480, mx: "auto", display: "flex", flexDirection: "column", gap: 2 }}>
      <Typography variant="h5">Next over — who bowls?</Typography>
      <TextField select label="Bowler" value={bowler} onChange={(e) => setBowler(e.target.value)}>
        {bowlingPlayers.map((p) => (
          <MenuItem key={p.id} value={p.id}>
            {displayName(p)}
          </MenuItem>
        ))}
      </TextField>
      <Button variant="contained" size="large" disabled={!bowler || submitting} onClick={confirm}>
        {submitting ? <CircularProgress size={20} /> : "Confirm bowler"}
      </Button>
    </Box>
  );
}

/** Mirrors mobile's _InningsCompleteStepState._completionReason. */
function completionReason(
  wickets: number,
  maxWickets: number,
  legalBallsBowled: number,
  totalOvers: number,
  target: number | null,
  runs: number,
): string {
  if (wickets >= maxWickets) return "All out";
  if (target != null && runs >= target) return "Target reached";
  if (legalBallsBowled >= totalOvers * 6) return "Overs completed";
  return "";
}

/** Both innings' scores are already known client-side at this point
 * (target = first innings' runs + 1) — mirrors mobile's
 * _InningsCompleteStepState._secondInningsOutcome. */
function secondInningsOutcome(runs: number, maxWickets: number, wickets: number, target: number): string {
  const firstInningsRuns = target - 1;
  if (runs > firstInningsRuns) {
    const wicketsLeft = maxWickets - wickets;
    return `Chase successful — won by ${wicketsLeft} wicket${wicketsLeft === 1 ? "" : "s"} (target was ${target})`;
  }
  if (runs < firstInningsRuns) {
    const short = firstInningsRuns - runs;
    return `Target not reached — fell short by ${short} run${short === 1 ? "" : "s"} (target was ${target})`;
  }
  return "Scores level — match tied";
}

function InningsCompleteStep({
  live,
  nameOf,
  navigate,
}: {
  live: LiveScoring;
  nameOf: (id: string | null | undefined) => string;
  navigate: ReturnType<typeof useNavigate>;
}) {
  const [submitting, setSubmitting] = useState(false);
  const [hoursDialogOpen, setHoursDialogOpen] = useState(false);
  const [resultDialog, setResultDialog] = useState<string | null>(null);

  const isSecondInnings = live.inningsNo === 2;
  const batting = useMemo(() => battingScorecard(live.deliveries), [live.deliveries]);
  const bowling = useMemo(() => bowlingFigures(live.deliveries), [live.deliveries]);
  const outcome =
    isSecondInnings && live.status.target != null
      ? secondInningsOutcome(live.status.runs, live.maxWickets, live.status.wickets, live.status.target)
      : null;

  // Not every path here got here via a push (e.g. reopening a match
  // already mid-second-innings), so there isn't always a previous route
  // to pop back to — but react-router's navigate(-1) degrades gracefully
  // (no-op-ish) rather than throwing, unlike go_router's context.pop().
  const goBackToMatch = () => navigate(-1);

  const finish = async (turfHoursPlayed?: number) => {
    setSubmitting(true);
    try {
      await live.actions.endInnings(turfHoursPlayed);
      if (isSecondInnings && outcome) {
        setResultDialog(outcome);
      } else {
        goBackToMatch();
      }
    } finally {
      setSubmitting(false);
    }
  };

  const handleFinishClick = () => {
    if (isSecondInnings) {
      setHoursDialogOpen(true);
    } else {
      finish();
    }
  };

  return (
    <Box sx={{ maxWidth: 640, mx: "auto", display: "flex", flexDirection: "column", gap: 2 }}>
      <Typography variant="h5">Innings complete</Typography>
      <Typography variant="body2" color="text.secondary">
        {completionReason(
          live.status.wickets,
          live.maxWickets,
          live.status.legalBallsBowled,
          live.totalOvers,
          live.status.target,
          live.status.runs,
        )}
      </Typography>
      <Typography variant="h6">
        {live.battingTeamName ?? ""} {live.status.runs}/{live.status.wickets} ({live.status.overDisplay} ov)
      </Typography>
      {outcome && <Typography variant="subtitle1">{outcome}</Typography>}

      <Card variant="outlined">
        <CardContent>
          <Typography variant="subtitle2" sx={{ mb: 1 }}>
            Batting
          </Typography>
          {batting.map((b) => (
            <Typography key={b.playerId} variant="body2">
              {nameOf(b.playerId)}: {b.runs} ({b.ballsFaced}) {b.isOut ? "" : "*"}
            </Typography>
          ))}
          <Typography variant="subtitle2" sx={{ mt: 2, mb: 1 }}>
            Bowling
          </Typography>
          {bowling.map((b) => (
            <Typography key={b.playerId} variant="body2">
              {nameOf(b.playerId)}: {Math.floor(b.ballsBowled / 6)}.{b.ballsBowled % 6}-{b.runsConceded}-{b.wickets}
            </Typography>
          ))}
        </CardContent>
      </Card>

      <Button variant="contained" size="large" disabled={submitting} onClick={handleFinishClick}>
        {submitting ? <CircularProgress size={20} /> : isSecondInnings ? "Finish match" : "Start 2nd innings"}
      </Button>

      <TurfHoursDialog
        open={hoursDialogOpen}
        onClose={() => setHoursDialogOpen(false)}
        onPick={(hours) => {
          setHoursDialogOpen(false);
          finish(hours);
        }}
      />

      <Dialog open={resultDialog != null}>
        <DialogTitle>Match result</DialogTitle>
        <DialogContent>{resultDialog}</DialogContent>
        <DialogActions>
          <Button onClick={goBackToMatch}>OK</Button>
        </DialogActions>
      </Dialog>
    </Box>
  );
}

/** Tap-only hours-played picker so the turf cost split (Cloud Function)
 * has something to divide — mirrors mobile's _promptTurfHours. */
function TurfHoursDialog({
  open,
  onClose,
  onPick,
}: {
  open: boolean;
  onClose: () => void;
  onPick: (hours: number) => void;
}) {
  return (
    <Dialog open={open} onClose={onClose}>
      <DialogTitle>Hours played?</DialogTitle>
      <DialogContent>
        <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap", pb: 1 }}>
          {[1, 1.5, 2, 2.5, 3, 3.5, 4].map((h) => (
            <Button key={h} variant="outlined" size="small" onClick={() => onPick(h)}>
              {h}h
            </Button>
          ))}
        </Stack>
      </DialogContent>
    </Dialog>
  );
}

function ScoringBoard({
  matchId,
  live,
  byId,
}: {
  matchId: string;
  live: LiveScoring;
  byId: Map<string, Player>;
}) {
  const [wicketOpen, setWicketOpen] = useState(false);
  const [retireOpen, setRetireOpen] = useState(false);
  const [changeBowlerOpen, setChangeBowlerOpen] = useState(false);
  const [transferUmpireOpen, setTransferUmpireOpen] = useState(false);
  const [overBanner, setOverBanner] = useState<OverCompleted | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [editTarget, setEditTarget] = useState<Delivery | null>(null);
  const correctDelivery = useCorrectDelivery();
  const transferUmpire = useTransferUmpire();
  const { user } = useAuth();

  const striker = live.status.strikerId ? byId.get(live.status.strikerId) : undefined;
  const nonStriker = live.status.nonStrikerId ? byId.get(live.status.nonStrikerId) : undefined;
  const bowler = live.status.bowlerId ? byId.get(live.status.bowlerId) : undefined;

  const currentOverDeliveries = useMemo(() => {
    if (live.deliveries.length === 0) return [];
    const lastOver = live.deliveries[live.deliveries.length - 1].overNumber;
    return live.deliveries.filter((d) => d.overNumber === lastOver);
  }, [live.deliveries]);

  // Umpires can also correct the immediately preceding over (a mis-tapped
  // ball is often only noticed once the next over is underway) — but no
  // further back than that, unlike the admin scorecard's edit-any-ball.
  const previousOverDeliveries = useMemo(() => {
    if (live.deliveries.length === 0) return [];
    const lastOver = live.deliveries[live.deliveries.length - 1].overNumber;
    return live.deliveries.filter((d) => d.overNumber === lastOver - 1);
  }, [live.deliveries]);

  const outIds = useMemo(
    () => new Set(live.deliveries.filter((d) => d.dismissal).map((d) => d.dismissal!.playerOutId)),
    [live.deliveries],
  );
  const availableNewBatsmen = live.battingPlayerIds
    .filter((id) => id !== live.status.strikerId && id !== live.status.nonStrikerId && !outIds.has(id))
    .map((id) => byId.get(id))
    .filter((p): p is Player => !!p);
  const bowlingTeamPlayers = live.bowlingPlayerIds.map((id) => byId.get(id)).filter((p): p is Player => !!p);
  const otherBowlers = live.bowlingPlayerIds
    .filter((id) => id !== live.status.bowlerId)
    .map((id) => byId.get(id))
    .filter((p): p is Player => !!p);
  const umpireTransferCandidates = [...live.battingPlayerIds, ...live.bowlingPlayerIds]
    .filter((id) => id !== live.match?.umpireId)
    .map((id) => byId.get(id))
    .filter((p): p is Player => !!p);

  const handleOutcome = async (event: EventInput) => {
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      const result = await live.actions.recordOutcome(event);
      if (result.overCompleted) setOverBanner(result.overCompleted);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to record that ball.");
    } finally {
      setBusy(false);
    }
  };

  const handleWicket = async (result: WicketDialogResult) => {
    setWicketOpen(false);
    await handleOutcome({
      outcome: "wicket",
      runsOffBat: result.runsOffBat,
      extraRuns: 0,
      dismissal: result.dismissal,
    });
  };

  const handleRetire = async (result: RetireBatsmanDialogResult) => {
    setRetireOpen(false);
    try {
      await live.actions.substituteBatsman(result.outgoingId, result.incomingId);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to substitute.");
    }
  };

  const handleChangeBowler = async (p: Player) => {
    setChangeBowlerOpen(false);
    await live.actions.setBowler(p.id);
  };

  const handleTransferUmpire = async (p: Player) => {
    setTransferUmpireOpen(false);
    if (!user || !matchId) return;
    try {
      await transferUmpire(matchId, p.id, user.uid);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to transfer umpiring.");
    }
  };

  const handleEditBall = async (newRuns: number) => {
    if (!editTarget || !live.inningsId) return;
    try {
      await correctDelivery(
        matchId,
        live.inningsId,
        live.deliveries,
        { totalOvers: live.totalOvers, maxWickets: live.maxWickets, target: live.status.target },
        {
          overNumber: editTarget.overNumber,
          ballInOverSeq: editTarget.ballInOverSeq,
          rebowlSeq: editTarget.rebowlSeq,
          newRuns,
        },
      );
      setEditTarget(null);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to correct that ball.");
    }
  };

  return (
    <Box sx={{ maxWidth: 640, mx: "auto", display: "flex", flexDirection: "column", gap: 2 }}>
      <Stack direction="row" sx={{ justifyContent: "space-between", alignItems: "baseline" }}>
        <Typography variant="h4">
          {live.status.runs}/{live.status.wickets}
        </Typography>
        <Typography variant="subtitle1">Ov {live.status.overDisplay}</Typography>
      </Stack>
      <Typography variant="body2" color="text.secondary">
        CRR {live.status.currentRunRate.toFixed(2)}
        {live.status.target != null &&
          ` • Target ${live.status.target} • Need ${live.status.requiredRuns} off ${live.status.ballsRemaining} balls (RRR ${live.status.requiredRunRate?.toFixed(2)})`}
      </Typography>

      <Stack direction="row" spacing={1} sx={{ alignItems: "center" }}>
        <Typography sx={{ flexGrow: 1 }}>
          {striker ? displayName(striker) : "—"}* &amp; {nonStriker ? displayName(nonStriker) : "—"} | Bowler:{" "}
          {bowler ? displayName(bowler) : "—"}
        </Typography>
        <Tooltip title="Retire / substitute batsman">
          <IconButton onClick={() => setRetireOpen(true)}>
            <SwapHorizIcon />
          </IconButton>
        </Tooltip>
        <Tooltip title="Change bowler">
          <IconButton onClick={() => setChangeBowlerOpen(true)}>
            <SportsCricketOutlinedIcon />
          </IconButton>
        </Tooltip>
        <Tooltip title="Transfer umpiring">
          <IconButton onClick={() => setTransferUmpireOpen(true)}>
            <AssignmentIndOutlinedIcon />
          </IconButton>
        </Tooltip>
      </Stack>

      {previousOverDeliveries.length > 0 && (
        <Box>
          <Typography variant="caption" color="text.secondary" sx={{ display: "block", mb: 0.5 }}>
            Previous over
          </Typography>
          <CurrentOverStrip deliveries={previousOverDeliveries} onTapBall={(d) => setEditTarget(d)} />
        </Box>
      )}
      <Box>
        {previousOverDeliveries.length > 0 && (
          <Typography variant="caption" color="text.secondary" sx={{ display: "block", mb: 0.5 }}>
            This over
          </Typography>
        )}
        <CurrentOverStrip deliveries={currentOverDeliveries} onTapBall={(d) => setEditTarget(d)} />
      </Box>

      <OutcomeButtonGrid onOutcome={handleOutcome} onWicketTapped={() => setWicketOpen(true)} disabled={busy} />

      {striker && nonStriker && (
        <WicketDialog
          open={wicketOpen}
          onClose={() => setWicketOpen(false)}
          onConfirm={handleWicket}
          striker={striker}
          nonStriker={nonStriker}
          bowlingTeamPlayers={bowlingTeamPlayers}
          availableNewBatsmen={availableNewBatsmen}
        />
      )}
      {striker && nonStriker && (
        <RetireBatsmanDialog
          open={retireOpen}
          onClose={() => setRetireOpen(false)}
          onConfirm={handleRetire}
          striker={striker}
          nonStriker={nonStriker}
          availableReplacements={availableNewBatsmen}
        />
      )}

      <Dialog open={changeBowlerOpen} onClose={() => setChangeBowlerOpen(false)}>
        <DialogTitle>Change bowler to</DialogTitle>
        <DialogContent sx={{ width: 300 }}>
          <Stack spacing={0.5}>
            {otherBowlers.map((p) => (
              <Button key={p.id} onClick={() => handleChangeBowler(p)}>
                {displayName(p)}
              </Button>
            ))}
          </Stack>
        </DialogContent>
      </Dialog>

      <Dialog open={transferUmpireOpen} onClose={() => setTransferUmpireOpen(false)}>
        <DialogTitle>Transfer umpiring to</DialogTitle>
        <DialogContent sx={{ width: 300 }}>
          <Stack spacing={0.5}>
            {umpireTransferCandidates.length === 0 && (
              <Typography variant="body2" color="text.secondary">
                No other match players to hand umpiring to.
              </Typography>
            )}
            {umpireTransferCandidates.map((p) => (
              <Button key={p.id} onClick={() => handleTransferUmpire(p)}>
                {displayName(p)}
              </Button>
            ))}
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setTransferUmpireOpen(false)}>Cancel</Button>
        </DialogActions>
      </Dialog>

      <Dialog open={editTarget != null} onClose={() => setEditTarget(null)}>
        <DialogTitle>Correct this ball's runs</DialogTitle>
        <DialogContent>
          <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap", pb: 1 }}>
            {[0, 1, 2, 3, 4, 6].map((r) => (
              <Button key={r} variant="outlined" onClick={() => handleEditBall(r)}>
                {r}
              </Button>
            ))}
          </Stack>
        </DialogContent>
      </Dialog>

      <Dialog open={overBanner != null} onClose={() => setOverBanner(null)}>
        <DialogTitle>End of over</DialogTitle>
        {overBanner && (
          <DialogContent>
            <Typography>
              This over: {overBanner.runs} runs, {overBanner.wickets} wicket(s)
            </Typography>
            <Typography sx={{ mt: 1 }}>
              {live.status.runs}/{live.status.wickets} ({live.status.overDisplay} ov)
            </Typography>
          </DialogContent>
        )}
        <DialogActions>
          <Button onClick={() => setOverBanner(null)}>Next over</Button>
        </DialogActions>
      </Dialog>

      <Snackbar open={error != null} autoHideDuration={5000} onClose={() => setError(null)}>
        <Alert severity="error" variant="filled">
          {error}
        </Alert>
      </Snackbar>
    </Box>
  );
}
