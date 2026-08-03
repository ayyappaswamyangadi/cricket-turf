import { useMemo, useState } from "react";
import {
  Alert,
  Avatar,
  Box,
  Button,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  IconButton,
  InputAdornment,
  MenuItem,
  Paper,
  Select,
  Snackbar,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  TextField,
  Toolbar,
  Tooltip,
  Typography,
  type SelectChangeEvent,
} from "@mui/material";
import SearchIcon from "@mui/icons-material/SearchOutlined";
import DeleteIcon from "@mui/icons-material/DeleteOutlined";
import { doc, updateDoc } from "firebase/firestore";
import { db } from "../firebase";
import { usePlayers } from "../hooks/usePlayers";
import { useSetUserRole } from "../hooks/useSetUserRole";
import { useDeleteUser } from "../hooks/useDeleteUser";
import { useAuth } from "../hooks/useAuth";
import type { AppRole, Player } from "../types/firestore";

const roleOptions: { value: AppRole | "all"; label: string }[] = [
  { value: "all", label: "All roles" },
  { value: "player", label: "Player" },
  { value: "umpire", label: "Umpire" },
  { value: "admin", label: "Admin" },
];

export default function PlayersPage() {
  const { data: players, loading } = usePlayers();
  const setUserRole = useSetUserRole();
  const deleteUser = useDeleteUser();
  const { user } = useAuth();

  const [busyId, setBusyId] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [roleFilter, setRoleFilter] = useState<AppRole | "all">("all");
  const [deleteTarget, setDeleteTarget] = useState<Player | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [snack, setSnack] = useState<{ message: string; severity: "success" | "error" } | null>(
    null,
  );

  const filtered = useMemo(() => {
    const term = search.trim().toLowerCase();
    return players.filter((p) => {
      if (roleFilter !== "all" && p.role !== roleFilter) return false;
      if (!term) return true;
      return p.name.toLowerCase().includes(term) || p.nickname.toLowerCase().includes(term);
    });
  }, [players, search, roleFilter]);

  const handleRoleChange = async (playerId: string, event: SelectChangeEvent) => {
    setBusyId(playerId);
    try {
      await setUserRole(playerId, event.target.value as AppRole);
    } finally {
      setBusyId(null);
    }
  };

  const toggleActive = async (playerId: string, isActive: boolean) => {
    setBusyId(playerId);
    try {
      await updateDoc(doc(db, "players", playerId), { isActive: !isActive });
    } finally {
      setBusyId(null);
    }
  };

  const handleDelete = async () => {
    if (!deleteTarget) return;
    setDeleting(true);
    try {
      await deleteUser(deleteTarget.id);
      setSnack({ message: `${deleteTarget.name} deleted.`, severity: "success" });
      setDeleteTarget(null);
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to delete this account.",
        severity: "error",
      });
    } finally {
      setDeleting(false);
    }
  };

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Players
      </Typography>

      <Paper variant="outlined" sx={{ mb: 2 }}>
        <Toolbar sx={{ gap: 2, flexWrap: "wrap", py: 1 }}>
          <TextField
            size="small"
            placeholder="Search name or nickname…"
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
            label="Role"
            value={roleFilter}
            onChange={(e) => setRoleFilter(e.target.value as AppRole | "all")}
            sx={{ minWidth: 150 }}
          >
            {roleOptions.map((opt) => (
              <MenuItem key={opt.value} value={opt.value}>
                {opt.label}
              </MenuItem>
            ))}
          </TextField>
        </Toolbar>
      </Paper>

      <Paper variant="outlined">
        <TableContainer>
        <Table size="small">
          <TableHead>
            <TableRow>
              <TableCell>Player</TableCell>
              <TableCell>Mobile</TableCell>
              <TableCell>Matches</TableCell>
              <TableCell>Runs</TableCell>
              <TableCell>Wickets</TableCell>
              <TableCell>Turf pending</TableCell>
              <TableCell>Role</TableCell>
              <TableCell>Status</TableCell>
              <TableCell align="right">Actions</TableCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {!loading &&
              filtered.map((p) => (
                <TableRow key={p.id} hover>
                  <TableCell>
                    <Box sx={{ display: "flex", alignItems: "center", gap: 1 }}>
                      <Avatar src={p.photoUrl ?? undefined} sx={{ width: 28, height: 28 }}>
                        {p.name.charAt(0)}
                      </Avatar>
                      {p.nickname || p.name}
                    </Box>
                  </TableCell>
                  <TableCell>{p.mobileNumber || "—"}</TableCell>
                  <TableCell>{p.stats?.totalMatches ?? 0}</TableCell>
                  <TableCell>{p.stats?.runs ?? 0}</TableCell>
                  <TableCell>{p.stats?.wickets ?? 0}</TableCell>
                  <TableCell>₹{p.turf?.pendingAmount ?? 0}</TableCell>
                  <TableCell>
                    <Select
                      size="small"
                      value={p.role}
                      disabled={busyId === p.id}
                      onChange={(e) => handleRoleChange(p.id, e)}
                    >
                      <MenuItem value="player">player</MenuItem>
                      <MenuItem value="umpire">umpire</MenuItem>
                      <MenuItem value="admin">admin</MenuItem>
                    </Select>
                  </TableCell>
                  <TableCell>
                    <Chip
                      label={p.isActive ? "Active" : "Inactive"}
                      color={p.isActive ? "success" : "default"}
                      size="small"
                      onClick={() => toggleActive(p.id, p.isActive)}
                      disabled={busyId === p.id}
                    />
                  </TableCell>
                  <TableCell align="right">
                    <Tooltip
                      title={
                        p.id === user?.uid
                          ? "You can't delete your own account"
                          : "Delete account"
                      }
                    >
                      <span>
                        <IconButton
                          size="small"
                          color="error"
                          disabled={p.id === user?.uid || busyId === p.id}
                          onClick={() => setDeleteTarget(p)}
                        >
                          <DeleteIcon fontSize="small" />
                        </IconButton>
                      </span>
                    </Tooltip>
                  </TableCell>
                </TableRow>
              ))}
            {!loading && filtered.length === 0 && (
              <TableRow>
                <TableCell colSpan={9}>
                  <Typography variant="body2" color="text.secondary" sx={{ py: 2 }}>
                    No players match this filter.
                  </Typography>
                </TableCell>
              </TableRow>
            )}
          </TableBody>
        </Table>
        </TableContainer>
      </Paper>

      <Dialog open={deleteTarget != null} onClose={() => (!deleting ? setDeleteTarget(null) : undefined)}>
        <DialogTitle>Delete {deleteTarget?.name}?</DialogTitle>
        <DialogContent>
          <DialogContentText>
            Permanently deletes their account — both the app profile and their sign-in — and
            removes them from the roster. Past match/stat records that reference them by id are
            unaffected. This cannot be undone.
          </DialogContentText>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setDeleteTarget(null)} disabled={deleting}>
            Cancel
          </Button>
          <Button color="error" onClick={handleDelete} disabled={deleting}>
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
        <Alert severity={snack?.severity ?? "success"} variant="filled">
          {snack?.message}
        </Alert>
      </Snackbar>
    </Box>
  );
}
