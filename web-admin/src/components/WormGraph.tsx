import { Box, Stack, Typography, useTheme } from "@mui/material";
import { CartesianGrid, Legend, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import type { WormGraphPoint } from "../lib/scoring/scorecardCalculator";

interface Props {
  innings1Points: WormGraphPoint[];
  innings1Label: string;
  innings2Points?: WormGraphPoint[] | null;
  innings2Label?: string | null;
}

/** Cumulative-runs-per-over comparison between the two innings — mirrors
 * mobile's worm_graph.dart. Merges both series onto a shared per-over
 * x-axis so recharts can plot them on one LineChart. */
export default function WormGraph({ innings1Points, innings1Label, innings2Points, innings2Label }: Props) {
  const theme = useTheme();

  if (innings1Points.length <= 1) {
    return (
      <Box sx={{ height: 160, display: "flex", alignItems: "center", justifyContent: "center" }}>
        <Typography variant="body2" color="text.secondary">
          Not enough overs yet to graph.
        </Typography>
      </Box>
    );
  }

  const maxOver = Math.max(
    innings1Points[innings1Points.length - 1]?.over ?? 0,
    innings2Points?.[innings2Points.length - 1]?.over ?? 0,
  );
  const byOver1 = new Map(innings1Points.map((p) => [p.over, p.cumulativeRuns]));
  const byOver2 = new Map((innings2Points ?? []).map((p) => [p.over, p.cumulativeRuns]));
  const data = Array.from({ length: maxOver + 1 }, (_, over) => ({
    over,
    [innings1Label]: byOver1.get(over),
    ...(innings2Points ? { [innings2Label ?? "Innings 2"]: byOver2.get(over) } : {}),
  }));

  return (
    <Stack spacing={1}>
      <Box sx={{ width: "100%", height: 260 }}>
        <ResponsiveContainer>
          <LineChart data={data}>
            <CartesianGrid strokeDasharray="3 3" />
            <XAxis dataKey="over" label={{ value: "Over", position: "insideBottom", offset: -4 }} />
            <YAxis label={{ value: "Runs", angle: -90, position: "insideLeft" }} />
            <Tooltip />
            <Legend />
            <Line type="monotone" dataKey={innings1Label} stroke={theme.palette.primary.main} dot={false} connectNulls />
            {innings2Points && (
              <Line
                type="monotone"
                dataKey={innings2Label ?? "Innings 2"}
                stroke={theme.palette.secondary.main}
                dot={false}
                connectNulls
              />
            )}
          </LineChart>
        </ResponsiveContainer>
      </Box>
    </Stack>
  );
}
