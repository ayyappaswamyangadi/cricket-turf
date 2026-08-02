import {
  Box,
  Chip,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  Typography,
} from "@mui/material";
import { useBets } from "../hooks/useBets";
import { useMatches } from "../hooks/useMatches";

export default function BetsPage() {
  const { data: bets, loading } = useBets();
  const { data: matches } = useMatches();

  const matchName = (id: string) => matches.find((m) => m.id === id)?.name ?? id;

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Bets
      </Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
        Bets are created from the match detail screen on mobile; settlement
        is computed automatically when the match completes.
      </Typography>
      <TableContainer>
        <Table size="small">
          <TableHead>
            <TableRow>
              <TableCell>Match</TableCell>
              <TableCell>Amount/player</TableCell>
              <TableCell>Participants</TableCell>
              <TableCell>Status</TableCell>
              <TableCell>Winner</TableCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {!loading &&
              bets.map((b) => (
                <TableRow key={b.id}>
                  <TableCell>{matchName(b.matchId)}</TableCell>
                  <TableCell>₹{b.amountPerPlayer}</TableCell>
                  <TableCell>{b.participants.length}</TableCell>
                  <TableCell>
                    <Chip
                      label={b.status}
                      color={b.status === "settled" ? "success" : "warning"}
                      size="small"
                    />
                  </TableCell>
                  <TableCell>{b.settlement?.winningTeamId ?? "—"}</TableCell>
                </TableRow>
              ))}
          </TableBody>
        </Table>
      </TableContainer>
    </Box>
  );
}
