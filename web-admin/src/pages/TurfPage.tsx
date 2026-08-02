import { useState } from "react";
import {
  Box,
  Button,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Grid,
  IconButton,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  TextField,
  Typography,
} from "@mui/material";
import EditIcon from "@mui/icons-material/EditOutlined";
import { doc, serverTimestamp, updateDoc } from "firebase/firestore";
import { db } from "../firebase";
import { useTurfs } from "../hooks/useTurf";
import { usePendingPayments } from "../hooks/usePayments";
import { usePlayers } from "../hooks/usePlayers";
import { useAuth } from "../hooks/useAuth";

export default function TurfPage() {
  const { data: turfs, createTurf, updateRate } = useTurfs();
  const { data: pendingPayments } = usePendingPayments();
  const { data: players } = usePlayers();
  const { user } = useAuth();

  const [addOpen, setAddOpen] = useState(false);
  const [editTurfId, setEditTurfId] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [address, setAddress] = useState("");
  const [rate, setRate] = useState("500");

  const playerName = (id: string) =>
    players.find((p) => p.id === id)?.nickname ||
    players.find((p) => p.id === id)?.name ||
    id;

  const handleCreate = async () => {
    await createTurf({ name, address, ratePerHour: Number(rate) || 500 });
    setAddOpen(false);
    setName("");
    setAddress("");
    setRate("500");
  };

  const handleRateSave = async () => {
    if (editTurfId) await updateRate(editTurfId, Number(rate) || 500);
    setEditTurfId(null);
  };

  const markPaid = async (paymentId: string) => {
    if (!user) return;
    await updateDoc(doc(db, "payments", paymentId), {
      status: "paid",
      paidAt: serverTimestamp(),
      markedPaidBy: user.uid,
    });
  };

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Turf
      </Typography>

      <Grid container spacing={2} sx={{ mb: 3 }}>
        <Grid size={{ xs: 12, md: 6 }}>
          <Box sx={{ display: "flex", justifyContent: "space-between", alignItems: "center", mb: 1 }}>
            <Typography variant="subtitle1">Venues</Typography>
            <Button size="small" onClick={() => setAddOpen(true)}>
              Add turf
            </Button>
          </Box>
          <TableContainer>
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>Name</TableCell>
                  <TableCell>Address</TableCell>
                  <TableCell>Rate/hr</TableCell>
                  <TableCell />
                </TableRow>
              </TableHead>
              <TableBody>
                {turfs.map((t) => (
                  <TableRow key={t.id}>
                    <TableCell>{t.name}</TableCell>
                    <TableCell>{t.address ?? "—"}</TableCell>
                    <TableCell>₹{t.ratePerHour}</TableCell>
                    <TableCell>
                      <IconButton
                        size="small"
                        onClick={() => {
                          setEditTurfId(t.id);
                          setRate(String(t.ratePerHour));
                        }}
                      >
                        <EditIcon fontSize="small" />
                      </IconButton>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </Grid>

        <Grid size={{ xs: 12, md: 6 }}>
          <Typography variant="subtitle1" sx={{ mb: 1 }}>
            Pending payments
          </Typography>
          <TableContainer>
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>Player</TableCell>
                  <TableCell>Amount</TableCell>
                  <TableCell />
                </TableRow>
              </TableHead>
              <TableBody>
                {pendingPayments.map((p) => (
                  <TableRow key={p.id}>
                    <TableCell>{playerName(p.playerId)}</TableCell>
                    <TableCell>₹{p.amount}</TableCell>
                    <TableCell>
                      <Button size="small" onClick={() => markPaid(p.id)}>
                        Mark paid
                      </Button>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </Grid>
      </Grid>

      <Dialog open={addOpen} onClose={() => setAddOpen(false)}>
        <DialogTitle>Add turf</DialogTitle>
        <DialogContent sx={{ display: "flex", flexDirection: "column", gap: 2, pt: 1, minWidth: 320 }}>
          <TextField label="Name" value={name} onChange={(e) => setName(e.target.value)} autoFocus />
          <TextField label="Address (optional)" value={address} onChange={(e) => setAddress(e.target.value)} />
          <TextField label="Rate per hour (₹)" type="number" value={rate} onChange={(e) => setRate(e.target.value)} />
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setAddOpen(false)}>Cancel</Button>
          <Button variant="contained" onClick={handleCreate}>
            Add
          </Button>
        </DialogActions>
      </Dialog>

      <Dialog open={editTurfId !== null} onClose={() => setEditTurfId(null)}>
        <DialogTitle>Update rate</DialogTitle>
        <DialogContent sx={{ pt: 1, minWidth: 280 }}>
          <TextField
            label="Rate per hour (₹)"
            type="number"
            value={rate}
            onChange={(e) => setRate(e.target.value)}
            fullWidth
            autoFocus
          />
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setEditTurfId(null)}>Cancel</Button>
          <Button variant="contained" onClick={handleRateSave}>
            Save
          </Button>
        </DialogActions>
      </Dialog>
    </Box>
  );
}
