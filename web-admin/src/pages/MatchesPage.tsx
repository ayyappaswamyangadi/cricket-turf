import { useMemo, useState } from "react";
import {
  Alert,
  Box,
  Button,
  Checkbox,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  InputAdornment,
  MenuItem,
  Paper,
  Snackbar,
  Stack,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  TextField,
  Toolbar,
  Typography,
} from "@mui/material";
import SearchIcon from "@mui/icons-material/SearchOutlined";
import DeleteIcon from "@mui/icons-material/DeleteOutlined";
import AddIcon from "@mui/icons-material/AddOutlined";
import { useNavigate } from "react-router-dom";
import { useAuth } from "../hooks/useAuth";
import { useMatches } from "../hooks/useMatches";
import { useDeleteMatch } from "../hooks/useDeleteMatch";
import { usePlayers } from "../hooks/usePlayers";
import { nameLookup } from "../lib/playerName";
import { DATE_FORMAT_HINT, formatTimestamp, formatTimestampDateTime } from "../lib/dateFormat";
import type { MatchStatus } from "../types/firestore";

const statusColor: Record<string, "default" | "success" | "warning" | "error"> = {
  scheduled: "default",
  toss_pending: "warning",
  live: "error",
  innings_break: "warning",
  paused: "error",
  completed: "success",
  abandoned: "default",
};

const statusOptions: { value: MatchStatus | "all"; label: string }[] = [
  { value: "all", label: "All statuses" },
  { value: "scheduled", label: "Scheduled" },
  { value: "toss_pending", label: "Toss pending" },
  { value: "live", label: "Live" },
  { value: "innings_break", label: "Innings break" },
  { value: "paused", label: "Paused" },
  { value: "completed", label: "Completed" },
  { value: "abandoned", label: "Abandoned" },
];

export default function MatchesPage() {
  const { data: matches, loading } = useMatches();
  const { data: players } = usePlayers();
  const { user } = useAuth();
  const deleteMatches = useDeleteMatch();
  const navigate = useNavigate();
  const umpireName = useMemo(() => nameLookup(players), [players]);

  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState<MatchStatus | "all">("all");
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [snack, setSnack] = useState<string | null>(null);

  const filtered = useMemo(() => {
    const term = search.trim().toLowerCase();
    return matches.filter((m) => {
      if (statusFilter !== "all" && m.status !== statusFilter) return false;
      if (!term) return true;
      return m.name.toLowerCase().includes(term) || m.venue.toLowerCase().includes(term);
    });
  }, [matches, search, statusFilter]);

  const allSelected = filtered.length > 0 && filtered.every((m) => selected.has(m.id));
  const someSelected = filtered.some((m) => selected.has(m.id));

  const toggleAll = () => {
    setSelected(allSelected ? new Set() : new Set(filtered.map((m) => m.id)));
  };

  const toggleOne = (id: string) => {
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  const handleBulkDelete = async () => {
    setDeleting(true);
    try {
      const targets = matches.filter((m) => selected.has(m.id));
      await deleteMatches(targets);
      setSnack(`Deleted ${targets.length} match${targets.length === 1 ? "" : "es"}.`);
      setSelected(new Set());
    } catch (e) {
      setSnack(e instanceof Error ? e.message : "Failed to delete matches.");
    } finally {
      setDeleting(false);
      setConfirmOpen(false);
    }
  };

  return (
    <Box>
      <Stack direction="row" sx={{ justifyContent: "space-between", alignItems: "flex-start", gap: 2, flexWrap: "wrap" }}>
        <Box>
          <Typography variant="h5" gutterBottom>
            Matches
          </Typography>
          <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
            Live scoring happens on players' phones. From here you can create a
            new match, delete matches (individually or in bulk), and edit any
            match's details or scorecard.
          </Typography>
        </Box>
        <Button
          variant="contained"
          startIcon={<AddIcon />}
          onClick={() => navigate("/admin/matches/new")}
          sx={{ flexShrink: 0 }}
        >
          New match
        </Button>
      </Stack>

      <Paper variant="outlined" sx={{ mb: 2 }}>
        <Toolbar sx={{ gap: 2, flexWrap: "wrap", py: 1 }}>
          <TextField
            size="small"
            placeholder="Search name or venue…"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            slotProps={{
              input: {
                startAdornment: (
                  <InputAdornment position="start">
                    <SearchIcon fontSize="small" />
                  </InputAdornment>
                ),
              },
            }}
            sx={{ minWidth: 220 }}
          />
          <TextField
            size="small"
            select
            label="Status"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value as MatchStatus | "all")}
            sx={{ minWidth: 160 }}
          >
            {statusOptions.map((opt) => (
              <MenuItem key={opt.value} value={opt.value}>
                {opt.label}
              </MenuItem>
            ))}
          </TextField>
          <Box sx={{ flexGrow: 1 }} />
          {someSelected && (
            <Button
              color="error"
              variant="outlined"
              startIcon={<DeleteIcon />}
              onClick={() => setConfirmOpen(true)}
            >
              Delete selected ({selected.size})
            </Button>
          )}
        </Toolbar>
      </Paper>

      <Paper variant="outlined">
        <TableContainer>
        <Table size="small">
          <TableHead>
            <TableRow>
              <TableCell padding="checkbox">
                <Checkbox
                  indeterminate={someSelected && !allSelected}
                  checked={allSelected}
                  onChange={toggleAll}
                />
              </TableCell>
              <TableCell>Name</TableCell>
              <TableCell>Venue</TableCell>
              <TableCell>Date {DATE_FORMAT_HINT}</TableCell>
              <TableCell>Overs</TableCell>
              <TableCell>Umpire</TableCell>
              <TableCell>You</TableCell>
              <TableCell>Status</TableCell>
              <TableCell>Result</TableCell>
              <TableCell>Created {DATE_FORMAT_HINT}</TableCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {!loading &&
              filtered.map((m) => (
                <TableRow key={m.id} hover selected={selected.has(m.id)}>
                  <TableCell padding="checkbox">
                    <Checkbox
                      checked={selected.has(m.id)}
                      onChange={() => toggleOne(m.id)}
                      onClick={(e) => e.stopPropagation()}
                    />
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {m.name}
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {m.venue}
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {formatTimestamp(m.date)}
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {m.overs}
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {umpireName(m.umpireId) || "—"}
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {user && (m.playerIds.includes(user.uid) || m.umpireId === user.uid) ? (
                      <Chip label="You're in" color="success" size="small" variant="outlined" />
                    ) : (
                      "—"
                    )}
                  </TableCell>
                  <TableCell onClick={() => navigate(`/admin/matches/${m.id}`)} sx={{ cursor: "pointer" }}>
                    <Chip
                      label={m.status.replace("_", " ")}
                      color={statusColor[m.status] ?? "default"}
                      size="small"
                    />
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {m.result?.margin ?? "—"}
                  </TableCell>
                  <TableCell
                    onClick={() => navigate(`/admin/matches/${m.id}`)}
                    sx={{ cursor: "pointer" }}
                  >
                    {formatTimestampDateTime(m.createdAt)}
                  </TableCell>
                </TableRow>
              ))}
            {!loading && filtered.length === 0 && (
              <TableRow>
                <TableCell colSpan={10}>
                  <Typography variant="body2" color="text.secondary" sx={{ py: 2 }}>
                    No matches match this filter.
                  </Typography>
                </TableCell>
              </TableRow>
            )}
          </TableBody>
        </Table>
        </TableContainer>
      </Paper>

      <Dialog open={confirmOpen} onClose={() => (!deleting ? setConfirmOpen(false) : undefined)}>
        <DialogTitle>Delete {selected.size} match{selected.size === 1 ? "" : "es"}?</DialogTitle>
        <DialogContent>
          <DialogContentText>
            Permanently deletes the selected match{selected.size === 1 ? "" : "es"} and all
            associated scoring data (rosters, innings, ball-by-ball history). For any that were
            completed, everyone's career stats, leaderboards, and turf dues from it are reversed
            too. This cannot be undone.
          </DialogContentText>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setConfirmOpen(false)} disabled={deleting}>
            Cancel
          </Button>
          <Button color="error" onClick={handleBulkDelete} disabled={deleting}>
            {deleting ? <CircularProgress size={18} /> : "Delete"}
          </Button>
        </DialogActions>
      </Dialog>

      <Snackbar
        open={snack != null}
        autoHideDuration={4000}
        onClose={() => setSnack(null)}
        anchorOrigin={{ vertical: "top", horizontal: "center" }}
      >
        <Alert severity={snack?.startsWith("Deleted") ? "success" : "error"} variant="filled">
          {snack}
        </Alert>
      </Snackbar>
    </Box>
  );
}
