import { useMemo } from "react";
import {
  Avatar,
  Card,
  CardContent,
  CircularProgress,
  Divider,
  Stack,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  Typography,
} from "@mui/material";
import { useBalls } from "../hooks/useBalls";
import { battingScorecard, bowlingFigures, fallOfWickets, oversDisplay } from "../lib/scoring/scorecardCalculator";
import { isLegalDelivery, overBallLabel } from "../lib/scoring/replayEngine";
import type { Delivery, InningsSummary } from "../types/firestore";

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

function bowlerNamesForOver(balls: Delivery[], nameOf: (id: string) => string): string {
  const seen: string[] = [];
  for (const b of balls) {
    if (seen[seen.length - 1] !== b.bowlerId) seen.push(b.bowlerId);
  }
  return Array.from(new Set(seen)).map(nameOf).join(" / ");
}

interface Props {
  inningsId: string;
  label: string;
  summary: InningsSummary | null;
  battingTeamName: string | undefined;
  nameOf: (id: string | null | undefined) => string;
}

/** Read-only twin of InningsScorecard.tsx (admin's version wires up
 * ball-run correction, which is admin-only) — same layout: score header,
 * batting/bowling tables, fall of wickets, ball-by-ball timeline. */
export default function PlayerScorecardCard({ inningsId, label, summary, battingTeamName, nameOf }: Props) {
  const { data: deliveries, loading } = useBalls(inningsId);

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

  if (loading) {
    return (
      <Card sx={{ flex: "1 1 100%" }}>
        <CardContent sx={{ display: "flex", justifyContent: "center" }}>
          <CircularProgress size={24} />
        </CardContent>
      </Card>
    );
  }

  if (deliveries.length === 0 && !summary) {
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
  const legalBalls = summary?.legalBallsBowled ?? deliveries.filter((d) => d.isLegalDelivery).length;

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
                        {b.ballsBowled === 0 ? "—" : ((b.runsConceded / b.ballsBowled) * 6).toFixed(2)}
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
                .map((w) => `${w.wicketNumber}-${w.teamRunsAtFall} (${nameOf(w.playerOutId)}, ${w.overNumber}.${w.ballInOverSeq})`)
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
            <Stack spacing={1}>
              {overs.map(([overNumber, balls]) => (
                <Stack key={overNumber} spacing={0.5}>
                  <Typography variant="caption" color="text.secondary">
                    Over {overNumber + 1} • {bowlerNamesForOver(balls, (id) => nameOf(id))} •{" "}
                    {balls.reduce((s, b) => s + b.totalRuns, 0)} runs
                  </Typography>
                  <Stack direction="row" spacing={0.75} sx={{ flexWrap: "wrap" }}>
                    {balls.map((b) => (
                      <Avatar
                        key={`${b.overNumber}_${b.ballInOverSeq}_${b.rebowlSeq}`}
                        sx={{
                          width: 30,
                          height: 30,
                          fontSize: 12,
                          bgcolor: outcomeColor[b.outcome] ?? "grey.400",
                          opacity: isLegalDelivery(b.outcome) ? 1 : 0.85,
                        }}
                        title={overBallLabel(b)}
                      >
                        {outcomeLabel(b)}
                      </Avatar>
                    ))}
                  </Stack>
                </Stack>
              ))}
            </Stack>
          </>
        )}
      </CardContent>
    </Card>
  );
}
