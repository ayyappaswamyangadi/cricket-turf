import { useMemo, useState } from "react";
import {
  Alert,
  Avatar,
  Box,
  Button,
  Card,
  CardContent,
  Checkbox,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Divider,
  FormControlLabel,
  MenuItem,
  Snackbar,
  Stack,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  TextField,
  Typography,
} from "@mui/material";
import { useBalls } from "../hooks/useBalls";
import { useCorrectDelivery } from "../hooks/useCorrectDelivery";
import { useEditDeliveryPlayers } from "../hooks/useEditDeliveryPlayers";
import {
  battingScorecard,
  bowlingFigures,
  fallOfWickets,
  oversDisplay,
} from "../lib/scoring/scorecardCalculator";
import { isLegalDelivery, overBallLabel } from "../lib/scoring/replayEngine";
import type { Delivery, DismissalType, InningsSummary } from "../types/firestore";

const dismissalLabel: Record<string, string> = {
  bowled: "b",
  caught: "c",
  lbw: "lbw",
  run_out: "run out",
  stumped: "st",
  hit_wicket: "hit wicket",
  retired_hurt: "retired hurt",
};

const outcomeColor: Record<string, string> = {
  dot: "grey.400",
  runs: "primary.main",
  wide: "warning.main",
  no_ball: "warning.main",
  bye: "info.main",
  leg_bye: "info.main",
  wicket: "error.main",
};

function outcomeLabel(d: Delivery): string {
  if (d.outcome === "wicket") return "W";
  if (d.outcome === "wide") return `${d.totalRuns}wd`;
  if (d.outcome === "no_ball") return "nb";
  if (d.outcome === "bye") return `${d.totalRuns}b`;
  if (d.outcome === "leg_bye") return `${d.totalRuns}lb`;
  return `${d.totalRuns}`;
}

/** Distinct bowlers who bowled part of an over, in order of appearance —
 * mirrors mobile's ball_timeline.dart _bowlerNames, needed since a
 * mid-over bowler change means one over can have more than one. */
function bowlerNamesForOver(balls: Delivery[], nameOf: (id: string) => string): string {
  const seen: string[] = [];
  for (const b of balls) {
    if (seen[seen.length - 1] !== b.bowlerId) seen.push(b.bowlerId);
  }
  const distinct = Array.from(new Set(seen));
  return distinct.map(nameOf).join(" / ");
}

const dismissalTypeOptions: DismissalType[] = [
  "bowled",
  "caught",
  "lbw",
  "run_out",
  "stumped",
  "hit_wicket",
  "retired_hurt",
];

interface Props {
  matchId: string;
  inningsId: string;
  label: string;
  summary: InningsSummary | null;
  battingTeamName: string | undefined;
  totalOvers: number;
  squadSize: number;
  battingPlayerIds: string[];
  bowlingPlayerIds: string[];
  nameOf: (id: string | null | undefined) => string;
}

export default function InningsScorecard({
  matchId,
  inningsId,
  label,
  summary,
  battingTeamName,
  totalOvers,
  squadSize,
  battingPlayerIds,
  bowlingPlayerIds,
  nameOf,
}: Props) {
  const { data: deliveries, loading } = useBalls(inningsId);
  const correctDelivery = useCorrectDelivery();
  const editDeliveryPlayers = useEditDeliveryPlayers();
  const maxWickets = squadSize > 1 ? squadSize - 1 : 1;

  const [editTarget, setEditTarget] = useState<Delivery | null>(null);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [editStriker, setEditStriker] = useState("");
  const [editNonStriker, setEditNonStriker] = useState("");
  const [editBowler, setEditBowler] = useState("");
  const [editDismissed, setEditDismissed] = useState(false);
  const [editDismissalType, setEditDismissalType] = useState<DismissalType>("bowled");
  const [editDismissalPlayerOutId, setEditDismissalPlayerOutId] = useState("");
  const [editDismissalFielderId, setEditDismissalFielderId] = useState("");
  const [savingPlayers, setSavingPlayers] = useState(false);

  const openEdit = (d: Delivery) => {
    setEditTarget(d);
    setEditStriker(d.strikerId);
    setEditNonStriker(d.nonStrikerId);
    setEditBowler(d.bowlerId);
    setEditDismissed(d.dismissal != null);
    setEditDismissalType(d.dismissal?.type ?? "bowled");
    setEditDismissalPlayerOutId(d.dismissal?.playerOutId ?? d.strikerId);
    setEditDismissalFielderId(d.dismissal?.fielderId ?? "");
  };

  const batting = useMemo(() => battingScorecard(deliveries), [deliveries]);
  const bowling = useMemo(() => bowlingFigures(deliveries), [deliveries]);
  const fow = useMemo(() => fallOfWickets(deliveries), [deliveries]);

  const overs = useMemo(() => {
    const byOver = new Map<number, Delivery[]>();
    for (const d of deliveries) {
      const list = byOver.get(d.overNumber) ?? [];
      list.push(d);
      byOver.set(d.overNumber, list);
    }
    return Array.from(byOver.entries()).sort((a, b) => b[0] - a[0]);
  }, [deliveries]);

  if (!loading && deliveries.length === 0 && !summary) {
    return (
      <Card sx={{ flex: "1 1 100%" }}>
        <CardContent>
          <Typography variant="overline" color="text.secondary">
            {label}
          </Typography>
          <Typography variant="body2" color="text.secondary">
            Hasn't started yet.
          </Typography>
        </CardContent>
      </Card>
    );
  }

  const runs = summary?.runs ?? deliveries.reduce((sum, d) => sum + d.totalRuns, 0);
  const wickets = summary?.wickets ?? deliveries.filter((d) => d.dismissal).length;
  const legalBalls =
    summary?.legalBallsBowled ?? deliveries.filter((d) => d.isLegalDelivery).length;

  const handleConfirmEdit = async (newRuns: number) => {
    if (!editTarget) return;
    setSaving(true);
    setError(null);
    try {
      await correctDelivery(
        matchId,
        inningsId,
        deliveries,
        { totalOvers, maxWickets, target: summary?.target ?? null },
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
    } finally {
      setSaving(false);
    }
  };

  const handleSavePlayers = async () => {
    if (!editTarget) return;
    setSavingPlayers(true);
    setError(null);
    try {
      await editDeliveryPlayers(matchId, inningsId, editTarget, {
        strikerId: editStriker,
        nonStrikerId: editNonStriker,
        bowlerId: editBowler,
        dismissal: editDismissed
          ? {
              type: editDismissalType,
              playerOutId: editDismissalPlayerOutId,
              fielderId: editDismissalFielderId || null,
              newBatsmanId: editTarget.dismissal?.newBatsmanId ?? null,
            }
          : null,
      });
      setEditTarget(null);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to correct that ball's players.");
    } finally {
      setSavingPlayers(false);
    }
  };

  return (
    <Card sx={{ flex: "1 1 100%" }}>
      <CardContent>
        <Typography variant="overline" color="text.secondary">
          {label}
        </Typography>
        <Typography variant="h6">
          {battingTeamName ?? ""} {runs}/{wickets}
        </Typography>
        <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
          {oversDisplay(legalBalls)} overs
          {summary && ` • CRR ${summary.currentRunRate.toFixed(2)}`}
          {summary?.target != null &&
            ` • Target ${summary.target} • Need ${summary.requiredRuns} off ${summary.ballsRemaining} balls`}
        </Typography>

        {batting.length > 0 && (
          <>
            <Typography variant="subtitle2" sx={{ mb: 1 }}>
              Batting
            </Typography>
            <TableContainer sx={{ mb: 2 }}>
              <Table size="small">
                <TableHead>
                  <TableRow>
                    <TableCell>Batter</TableCell>
                    <TableCell align="right">R</TableCell>
                    <TableCell align="right">B</TableCell>
                    <TableCell align="right">4s</TableCell>
                    <TableCell align="right">6s</TableCell>
                    <TableCell align="right">SR</TableCell>
                    <TableCell>Dismissal</TableCell>
                  </TableRow>
                </TableHead>
                <TableBody>
                  {batting.map((b) => (
                    <TableRow key={b.playerId}>
                      <TableCell>{nameOf(b.playerId)}</TableCell>
                      <TableCell align="right">{b.runs}</TableCell>
                      <TableCell align="right">{b.ballsFaced}</TableCell>
                      <TableCell align="right">{b.fours}</TableCell>
                      <TableCell align="right">{b.sixes}</TableCell>
                      <TableCell align="right">
                        {b.ballsFaced === 0 ? "—" : ((b.runs / b.ballsFaced) * 100).toFixed(1)}
                      </TableCell>
                      <TableCell>
                        {b.isOut && b.dismissalType
                          ? `${dismissalLabel[b.dismissalType] ?? b.dismissalType} ${
                              b.dismissalType !== "run_out" ? nameOf(b.dismissalBowlerId) : ""
                            }${b.dismissalFielderId ? ` c ${nameOf(b.dismissalFielderId)}` : ""}`
                          : "not out"}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </TableContainer>
          </>
        )}

        {bowling.length > 0 && (
          <>
            <Typography variant="subtitle2" sx={{ mb: 1 }}>
              Bowling
            </Typography>
            <TableContainer sx={{ mb: 2 }}>
              <Table size="small">
                <TableHead>
                  <TableRow>
                    <TableCell>Bowler</TableCell>
                    <TableCell align="right">O</TableCell>
                    <TableCell align="right">R</TableCell>
                    <TableCell align="right">W</TableCell>
                    <TableCell align="right">Econ</TableCell>
                  </TableRow>
                </TableHead>
                <TableBody>
                  {bowling.map((b) => (
                    <TableRow key={b.playerId}>
                      <TableCell>{nameOf(b.playerId)}</TableCell>
                      <TableCell align="right">{oversDisplay(b.ballsBowled)}</TableCell>
                      <TableCell align="right">{b.runsConceded}</TableCell>
                      <TableCell align="right">{b.wickets}</TableCell>
                      <TableCell align="right">
                        {b.ballsBowled === 0
                          ? "—"
                          : ((b.runsConceded / b.ballsBowled) * 6).toFixed(2)}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </TableContainer>
          </>
        )}

        {fow.length > 0 && (
          <>
            <Typography variant="subtitle2" sx={{ mb: 1 }}>
              Fall of wickets
            </Typography>
            <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
              {fow
                .map(
                  (w) =>
                    `${w.wicketNumber}-${w.teamRunsAtFall} (${nameOf(w.playerOutId)}, ${w.overNumber}.${w.ballInOverSeq})`,
                )
                .join(", ")}
            </Typography>
          </>
        )}

        {overs.length > 0 && (
          <>
            <Divider sx={{ mb: 2 }} />
            <Typography variant="subtitle2" sx={{ mb: 1 }}>
              Ball by ball
            </Typography>
            <Typography variant="caption" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Click any ball to correct it — batsman, bowler, dismissed player, and (for a
              dot/runs ball) its runs.
            </Typography>
            <Stack spacing={1}>
              {overs.map(([overNumber, balls]) => (
                <Box key={overNumber}>
                  <Typography variant="caption" color="text.secondary">
                    Over {overNumber + 1} • {bowlerNamesForOver(balls, (id) => nameOf(id))} •{" "}
                    {balls.reduce((s, b) => s + b.totalRuns, 0)} runs
                  </Typography>
                  <Stack direction="row" spacing={0.75} sx={{ mt: 0.5, flexWrap: "wrap" }}>
                    {balls.map((b) => (
                      <Avatar
                        key={`${b.overNumber}_${b.ballInOverSeq}_${b.rebowlSeq}`}
                        onClick={() => openEdit(b)}
                        sx={{
                          width: 30,
                          height: 30,
                          fontSize: 12,
                          bgcolor: outcomeColor[b.outcome] ?? "grey.400",
                          cursor: "pointer",
                          opacity: isLegalDelivery(b.outcome) ? 1 : 0.85,
                        }}
                        title={`Edit ${overBallLabel(b)}`}
                      >
                        {outcomeLabel(b)}
                      </Avatar>
                    ))}
                  </Stack>
                </Box>
              ))}
            </Stack>
          </>
        )}
      </CardContent>

      <Dialog
        open={editTarget != null}
        onClose={() => (!saving && !savingPlayers ? setEditTarget(null) : undefined)}
        maxWidth="xs"
        fullWidth
      >
        <DialogTitle>{editTarget ? `Correct ${overBallLabel(editTarget)}` : ""}</DialogTitle>
        <DialogContent sx={{ display: "flex", flexDirection: "column", gap: 2 }}>
          {(editTarget?.outcome === "dot" || editTarget?.outcome === "runs") && (
            <Box>
              <Typography variant="caption" color="text.secondary" sx={{ display: "block", mb: 0.5 }}>
                Runs
              </Typography>
              <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap" }}>
                {[0, 1, 2, 3, 4, 6].map((r) => (
                  <Chip
                    key={r}
                    label={`${r} run${r === 1 ? "" : "s"}`}
                    clickable
                    disabled={saving}
                    onClick={() => handleConfirmEdit(r)}
                  />
                ))}
              </Stack>
              {saving && <CircularProgress size={16} sx={{ mt: 1 }} />}
            </Box>
          )}

          <Divider />

          <Typography variant="caption" color="text.secondary">
            Batsman / bowler
          </Typography>
          <TextField
            select
            label="Striker"
            size="small"
            value={editStriker}
            onChange={(e) => setEditStriker(e.target.value)}
          >
            {battingPlayerIds.map((id) => (
              <MenuItem key={id} value={id}>
                {nameOf(id)}
              </MenuItem>
            ))}
          </TextField>
          <TextField
            select
            label="Non-striker"
            size="small"
            value={editNonStriker}
            onChange={(e) => setEditNonStriker(e.target.value)}
          >
            {battingPlayerIds.map((id) => (
              <MenuItem key={id} value={id}>
                {nameOf(id)}
              </MenuItem>
            ))}
          </TextField>
          <TextField
            select
            label="Bowler"
            size="small"
            value={editBowler}
            onChange={(e) => setEditBowler(e.target.value)}
          >
            {bowlingPlayerIds.map((id) => (
              <MenuItem key={id} value={id}>
                {nameOf(id)}
              </MenuItem>
            ))}
          </TextField>

          <FormControlLabel
            control={
              <Checkbox
                checked={editDismissed}
                onChange={(e) => setEditDismissed(e.target.checked)}
              />
            }
            label="A batsman was dismissed on this ball"
          />
          {editDismissed && (
            <>
              <TextField
                select
                label="Batsman out"
                size="small"
                value={editDismissalPlayerOutId}
                onChange={(e) => setEditDismissalPlayerOutId(e.target.value)}
              >
                {[editStriker, editNonStriker].filter(Boolean).map((id) => (
                  <MenuItem key={id} value={id}>
                    {nameOf(id)}
                  </MenuItem>
                ))}
              </TextField>
              <TextField
                select
                label="Dismissal type"
                size="small"
                value={editDismissalType}
                onChange={(e) => setEditDismissalType(e.target.value as DismissalType)}
              >
                {dismissalTypeOptions.map((t) => (
                  <MenuItem key={t} value={t}>
                    {dismissalLabel[t] ?? t}
                  </MenuItem>
                ))}
              </TextField>
              <TextField
                select
                label="Fielder (optional)"
                size="small"
                value={editDismissalFielderId}
                onChange={(e) => setEditDismissalFielderId(e.target.value)}
              >
                <MenuItem value="">—</MenuItem>
                {bowlingPlayerIds.map((id) => (
                  <MenuItem key={id} value={id}>
                    {nameOf(id)}
                  </MenuItem>
                ))}
              </TextField>
            </>
          )}
        </DialogContent>
        <DialogActions>
          {savingPlayers && <CircularProgress size={18} sx={{ mr: 1 }} />}
          <Button onClick={() => setEditTarget(null)} disabled={saving || savingPlayers}>
            Close
          </Button>
          <Button
            variant="contained"
            onClick={handleSavePlayers}
            disabled={saving || savingPlayers || !editStriker || !editNonStriker || !editBowler}
          >
            Save
          </Button>
        </DialogActions>
      </Dialog>

      <Snackbar open={error != null} autoHideDuration={5000} onClose={() => setError(null)}>
        <Alert severity="error" variant="filled">
          {error}
        </Alert>
      </Snackbar>
    </Card>
  );
}
