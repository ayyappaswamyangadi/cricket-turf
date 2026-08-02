import { useState } from "react";
import { useParams } from "react-router-dom";
import { Box, CircularProgress, Tab, Tabs, Typography } from "@mui/material";
import { useMatchWithTeams } from "../../hooks/useMatchWithTeams";
import { useInningsSummary } from "../../hooks/useInningsSummary";
import { useBalls } from "../../hooks/useBalls";
import { usePlayers } from "../../hooks/usePlayers";
import { nameLookup } from "../../lib/playerName";
import { wormGraphPoints } from "../../lib/scoring/scorecardCalculator";
import PlayerScorecardCard from "../../components/PlayerScorecardCard";
import WormGraph from "../../components/WormGraph";

/** Live/final score, worm graph, and both innings' full scorecards for
 * one match — mirrors mobile's scoreboard_screen.dart, minus the
 * admin-only ball-run-correction affordance (see PlayerScorecardCard). */
export default function ScoreboardPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const { match, teamA, teamB, loading } = useMatchWithTeams(matchId);
  const { data: players } = usePlayers();
  const nameOf = nameLookup(players);
  const [tab, setTab] = useState(0);

  const innings1Id = matchId ? `${matchId}_1` : null;
  const innings2Id = matchId ? `${matchId}_2` : null;
  const innings1 = useInningsSummary(innings1Id);
  const hasSecondInnings = (match.data?.currentInningsNo ?? 1) >= 2;
  const innings2 = useInningsSummary(hasSecondInnings ? innings2Id : null);

  const { data: innings1Deliveries } = useBalls(innings1Id);
  const { data: innings2Deliveries } = useBalls(hasSecondInnings ? innings2Id : null);

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!match.data) {
    return <Typography>Match not found.</Typography>;
  }
  const m = match.data;

  const battingTeamName = (inningsNo: 1 | 2, battingTeamId: string | undefined) => {
    const id =
      battingTeamId ??
      (inningsNo === 1 ? m.battingFirstTeamId : m.battingFirstTeamId === m.teamAId ? m.teamBId : m.teamAId);
    if (id === m.teamAId) return teamA.data?.name;
    if (id === m.teamBId) return teamB.data?.name;
    return undefined;
  };

  const tabs = ["Innings 1", ...(hasSecondInnings ? ["Innings 2"] : []), "Worm graph"];

  return (
    <Box>
      <Typography variant="h5" sx={{ mb: 2 }}>
        Scoreboard
      </Typography>
      <Tabs value={tab} onChange={(_, v) => setTab(v)} sx={{ mb: 2 }}>
        {tabs.map((t) => (
          <Tab key={t} label={t} />
        ))}
      </Tabs>

      {tab === 0 && innings1Id && (
        <PlayerScorecardCard
          inningsId={innings1Id}
          label="Innings 1"
          summary={innings1.data}
          battingTeamName={battingTeamName(1, innings1.data?.battingTeamId)}
          nameOf={nameOf}
        />
      )}
      {hasSecondInnings && tab === 1 && innings2Id && (
        <PlayerScorecardCard
          inningsId={innings2Id}
          label="Innings 2"
          summary={innings2.data}
          battingTeamName={battingTeamName(2, innings2.data?.battingTeamId)}
          nameOf={nameOf}
        />
      )}
      {tab === tabs.length - 1 && (
        <WormGraph
          innings1Points={wormGraphPoints(innings1Deliveries)}
          innings1Label="Innings 1"
          innings2Points={hasSecondInnings ? wormGraphPoints(innings2Deliveries) : null}
          innings2Label={hasSecondInnings ? "Innings 2" : null}
        />
      )}
    </Box>
  );
}
