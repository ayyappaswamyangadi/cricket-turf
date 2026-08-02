import {
  Box,
  Card,
  CardContent,
  Grid,
  Typography,
} from "@mui/material";
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { useMatches } from "../hooks/useMatches";
import { usePlayers } from "../hooks/usePlayers";
import { usePendingPayments, useAllPayments } from "../hooks/usePayments";
import { useStatistics } from "../hooks/useStatistics";

const TURF_COLORS = ["#2E7D32", "#EF6C00"];

function StatCard({ label, value }: { label: string; value: string | number }) {
  return (
    <Card variant="outlined">
      <CardContent>
        <Typography variant="body2" color="text.secondary">
          {label}
        </Typography>
        <Typography variant="h4" sx={{ wordBreak: "break-word" }}>
          {value}
        </Typography>
      </CardContent>
    </Card>
  );
}

export default function DashboardPage() {
  const { data: matches } = useMatches();
  const { data: players } = usePlayers();
  const { data: pendingPayments } = usePendingPayments();
  const { data: allPayments } = useAllPayments();
  const { data: stats } = useStatistics("overall");

  const live = matches.filter((m) => m.status === "live" || m.status === "innings_break");
  // Rounded to avoid floating-point summation artifacts (e.g. 6500.000000000001)
  // leaking into the stat tile and blowing out its width.
  const pendingTotal = Math.round(pendingPayments.reduce((sum, p) => sum + p.amount, 0) * 100) / 100;
  const paidTotal =
    Math.round(
      allPayments.filter((p) => p.status === "paid").reduce((sum, p) => sum + p.amount, 0) * 100,
    ) / 100;

  const nameFor = (id: string) => players.find((p) => p.id === id)?.nickname || players.find((p) => p.id === id)?.name || id;

  const runsChartData = (stats?.mostRuns ?? []).slice(0, 5).map((e) => ({
    name: nameFor(e.playerId),
    runs: e.value,
  }));

  const turfChartData = [
    { name: "Collected", value: paidTotal },
    { name: "Pending", value: pendingTotal },
  ];

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Dashboard
      </Typography>
      <Grid container spacing={2} sx={{ mb: 3 }}>
        <Grid size={{ xs: 12, sm: 6, md: 3 }}>
          <StatCard label="Total matches" value={matches.length} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, md: 3 }}>
          <StatCard label="Live now" value={live.length} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, md: 3 }}>
          <StatCard label="Active players" value={players.filter((p) => p.isActive).length} />
        </Grid>
        <Grid size={{ xs: 12, sm: 6, md: 3 }}>
          <StatCard label="Turf pending" value={`₹${pendingTotal}`} />
        </Grid>
      </Grid>

      <Grid container spacing={2}>
        <Grid size={{ xs: 12, md: 7 }}>
          <Card variant="outlined">
            <CardContent>
              <Typography variant="subtitle1" gutterBottom>
                Top run scorers (overall)
              </Typography>
              <Box sx={{ width: "100%", height: 300 }}>
                <ResponsiveContainer>
                  <BarChart data={runsChartData}>
                    <CartesianGrid strokeDasharray="3 3" />
                    <XAxis dataKey="name" />
                    <YAxis />
                    <Tooltip />
                    <Bar dataKey="runs" fill="#2E7D32" radius={[4, 4, 0, 0]} />
                  </BarChart>
                </ResponsiveContainer>
              </Box>
            </CardContent>
          </Card>
        </Grid>

        <Grid size={{ xs: 12, md: 5 }}>
          <Card variant="outlined">
            <CardContent>
              <Typography variant="subtitle1" gutterBottom>
                Turf collected vs pending
              </Typography>
              <Box sx={{ width: "100%", height: 300 }}>
                <ResponsiveContainer>
                  <PieChart>
                    <Pie data={turfChartData} dataKey="value" nameKey="name" outerRadius={90} label>
                      {turfChartData.map((entry, i) => (
                        <Cell key={entry.name} fill={TURF_COLORS[i % TURF_COLORS.length]} />
                      ))}
                    </Pie>
                    <Tooltip formatter={(value) => `₹${value}`} />
                    <Legend />
                  </PieChart>
                </ResponsiveContainer>
              </Box>
            </CardContent>
          </Card>
        </Grid>
      </Grid>
    </Box>
  );
}
