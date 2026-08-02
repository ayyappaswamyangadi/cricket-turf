import { useMemo, useState } from "react";
import {
  Avatar,
  Box,
  Card,
  CardContent,
  List,
  ListItem,
  ListItemAvatar,
  ListItemText,
  MenuItem,
  Stack,
  TextField,
  ToggleButton,
  ToggleButtonGroup,
  Typography,
} from "@mui/material";
import EmojiEventsIcon from "@mui/icons-material/EmojiEvents";
import { useStatistics } from "../../hooks/useStatistics";
import { usePlayers } from "../../hooks/usePlayers";
import { nameLookup } from "../../lib/playerName";
import { OVERALL, currentMonthly, currentWeekly, currentYearly } from "../../lib/periodKey";
import type { LeaderboardEntry, StatisticsSnapshot } from "../../types/firestore";

type PeriodOption = "overall" | "yearly" | "monthly" | "weekly";

const periodKeyFor: Record<PeriodOption, string> = {
  overall: OVERALL,
  yearly: currentYearly(),
  monthly: currentMonthly(),
  weekly: currentWeekly(),
};

const periodLabel: Record<PeriodOption, string> = {
  overall: "Overall",
  yearly: "This year",
  monthly: "This month",
  weekly: "This week",
};

interface MetricConfig {
  key: string;
  label: string;
  unit: string;
  entriesFrom: (s: StatisticsSnapshot) => LeaderboardEntry[] | undefined;
  formatValue?: (v: number) => string;
}

const metrics: MetricConfig[] = [
  { key: "runs", label: "Most Runs", unit: "runs", entriesFrom: (s) => s.mostRuns },
  { key: "wickets", label: "Most Wickets", unit: "wkts", entriesFrom: (s) => s.mostWickets },
  { key: "wins", label: "Most Wins", unit: "wins", entriesFrom: (s) => s.mostWins },
  { key: "mvp", label: "Most MVP", unit: "awards", entriesFrom: (s) => s.mostMvp },
  {
    key: "strikeRate",
    label: "Best Strike Rate",
    unit: "SR",
    entriesFrom: (s) => s.bestStrikeRate,
    formatValue: (v) => v.toFixed(1),
  },
  {
    key: "economy",
    label: "Best Economy",
    unit: "econ",
    entriesFrom: (s) => s.bestEconomy,
    formatValue: (v) => v.toFixed(1),
  },
  {
    key: "average",
    label: "Highest Average",
    unit: "avg",
    entriesFrom: (s) => s.highestAverage,
    formatValue: (v) => v.toFixed(1),
  },
  { key: "sixes", label: "Most Sixes", unit: "sixes", entriesFrom: (s) => s.mostSixes },
  { key: "fours", label: "Most Fours", unit: "fours", entriesFrom: (s) => s.mostFours },
  { key: "turfPaid", label: "Most Turf Paid", unit: "₹", entriesFrom: (s) => s.mostTurfPaid },
  { key: "turfPending", label: "Pending Turf Amount", unit: "₹", entriesFrom: (s) => s.pendingTurfAmount },
];

/** Period selector + metric dropdown + leaderboard, plus orange/purple
 * cap cards for the overall period — mirrors mobile's
 * statistics_screen.dart. */
export default function StatisticsPage() {
  const [period, setPeriod] = useState<PeriodOption>("overall");
  const [metricKey, setMetricKey] = useState("runs");
  const { data: stats, loading } = useStatistics(periodKeyFor[period]);
  const { data: players } = usePlayers();
  const nameOf = nameLookup(players);

  const availableMetrics = useMemo(
    () => (stats ? metrics.filter((m) => m.entriesFrom(stats) !== undefined) : []),
    [stats],
  );
  const metric = availableMetrics.find((m) => m.key === metricKey) ?? availableMetrics[0];

  return (
    <Box>
      <ToggleButtonGroup
        exclusive
        value={period}
        onChange={(_, v) => v && setPeriod(v)}
        size="small"
        sx={{ mb: 2 }}
      >
        {(Object.keys(periodLabel) as PeriodOption[]).map((p) => (
          <ToggleButton key={p} value={p}>
            {periodLabel[p]}
          </ToggleButton>
        ))}
      </ToggleButtonGroup>

      <TextField
        select
        label="Metric"
        size="small"
        sx={{ display: "block", mb: 3, maxWidth: 280 }}
        value={metric?.key ?? ""}
        onChange={(e) => setMetricKey(e.target.value)}
        disabled={availableMetrics.length === 0}
      >
        {availableMetrics.map((m) => (
          <MenuItem key={m.key} value={m.key}>
            {m.label}
          </MenuItem>
        ))}
      </TextField>

      {!loading && stats && period === "overall" && (stats.orangeCap || stats.purpleCap) && (
        <Stack direction="row" spacing={2} sx={{ justifyContent: "center", mb: 3 }}>
          {stats.orangeCap && (
            <Card variant="outlined" sx={{ bgcolor: "rgba(255,152,0,0.12)" }}>
              <CardContent sx={{ textAlign: "center" }}>
                <EmojiEventsIcon sx={{ color: "orange" }} />
                <Typography variant="body2" color="text.secondary">
                  Orange Cap
                </Typography>
                <Typography variant="subtitle1">{nameOf(stats.orangeCap.playerId)}</Typography>
              </CardContent>
            </Card>
          )}
          {stats.purpleCap && (
            <Card variant="outlined" sx={{ bgcolor: "rgba(156,39,176,0.12)" }}>
              <CardContent sx={{ textAlign: "center" }}>
                <EmojiEventsIcon sx={{ color: "purple" }} />
                <Typography variant="body2" color="text.secondary">
                  Purple Cap
                </Typography>
                <Typography variant="subtitle1">{nameOf(stats.purpleCap.playerId)}</Typography>
              </CardContent>
            </Card>
          )}
        </Stack>
      )}

      {stats && metric && (
        <List>
          {(metric.entriesFrom(stats) ?? []).map((entry, i) => (
            <ListItem key={entry.playerId}>
              <ListItemAvatar>
                <Avatar>{i + 1}</Avatar>
              </ListItemAvatar>
              <ListItemText primary={nameOf(entry.playerId)} />
              <Typography variant="body2">
                {metric.formatValue ? metric.formatValue(entry.value) : entry.value} {metric.unit}
              </Typography>
            </ListItem>
          ))}
          {(metric.entriesFrom(stats) ?? []).length === 0 && (
            <Typography variant="body2" color="text.secondary">
              No data yet for this period.
            </Typography>
          )}
        </List>
      )}
    </Box>
  );
}
