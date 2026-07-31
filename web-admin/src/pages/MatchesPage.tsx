import {
  Box,
  Chip,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow,
  Typography,
} from "@mui/material";
import { useMatches } from "../hooks/useMatches";

const statusColor: Record<string, "default" | "success" | "warning" | "error"> = {
  scheduled: "default",
  toss_pending: "warning",
  live: "error",
  innings_break: "warning",
  completed: "success",
  abandoned: "default",
};

export default function MatchesPage() {
  const { data: matches, loading } = useMatches();

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Matches
      </Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
        Match creation and live scoring happen on the umpire's phone — this
        is a read-only view for oversight and reporting.
      </Typography>
      <Table size="small">
        <TableHead>
          <TableRow>
            <TableCell>Name</TableCell>
            <TableCell>Venue</TableCell>
            <TableCell>Date</TableCell>
            <TableCell>Overs</TableCell>
            <TableCell>Status</TableCell>
            <TableCell>Result</TableCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {!loading &&
            matches.map((m) => (
              <TableRow key={m.id} hover>
                <TableCell>{m.name}</TableCell>
                <TableCell>{m.venue}</TableCell>
                <TableCell>{m.date?.toDate().toLocaleDateString()}</TableCell>
                <TableCell>{m.overs}</TableCell>
                <TableCell>
                  <Chip
                    label={m.status.replace("_", " ")}
                    color={statusColor[m.status] ?? "default"}
                    size="small"
                  />
                </TableCell>
                <TableCell>{m.result?.margin ?? "—"}</TableCell>
              </TableRow>
            ))}
        </TableBody>
      </Table>
    </Box>
  );
}
