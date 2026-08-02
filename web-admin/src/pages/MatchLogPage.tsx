import { useEffect, useMemo, useState } from "react";
import { useNavigate, useParams, Link as RouterLink } from "react-router-dom";
import {
  Alert,
  Box,
  Breadcrumbs,
  Button,
  Card,
  CardContent,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  Divider,
  Link,
  MenuItem,
  Snackbar,
  Stack,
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
import DeleteIcon from "@mui/icons-material/DeleteOutlined";
import { useMatchLog } from "../hooks/useMatchLog";
import { usePlayers } from "../hooks/usePlayers";
import { useUpdateMatch } from "../hooks/useUpdateMatch";
import { useDeleteMatch } from "../hooks/useDeleteMatch";
import InningsScorecard from "../components/InningsScorecard";
import type { Team } from "../types/firestore";

const statusColor: Record<string, "default" | "success" | "warning" | "error"> = {
  scheduled: "default",
  toss_pending: "warning",
  live: "error",
  innings_break: "warning",
  completed: "success",
  abandoned: "default",
};

function toDateInputValue(date: Date): string {
  const tzOffset = date.getTimezoneOffset() * 60000;
  return new Date(date.getTime() - tzOffset).toISOString().slice(0, 10);
}

/** Everything the admin needs to audit — and now edit — one match: who
 * created it, both rosters, the toss, the full umpire assignment/
 * transfer history, each innings' full scorecard (batting, bowling,
 * fall of wickets, ball-by-ball with run-correction), and inline
 * editing of the match's own details/result. */
export default function MatchLogPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const navigate = useNavigate();
  const { match, teamA, teamB, innings1, innings2, umpireLog, loading } =
    useMatchLog(matchId);
  const { data: players } = usePlayers();
  const updateMatch = useUpdateMatch();
  const deleteMatch = useDeleteMatch();

  const nameOf = (playerId: string | null | undefined) => {
    if (!playerId) return "—";
    const player = players.find((p) => p.id === playerId);
    return player ? player.nickname || player.name : playerId;
  };

  const [editing, setEditing] = useState(false);
  const [saving, setSaving] = useState(false);
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [snack, setSnack] = useState<{ message: string; severity: "success" | "error" } | null>(
    null,
  );

  const [name, setName] = useState("");
  const [venue, setVenue] = useState("");
  const [date, setDate] = useState("");
  const [overs, setOvers] = useState(0);
  const [winnerTeamId, setWinnerTeamId] = useState<string>("");
  const [margin, setMargin] = useState("");
  const [playerOfMatchId, setPlayerOfMatchId] = useState<string>("");

  const m = match.data;

  useEffect(() => {
    if (!m) return;
    setName(m.name);
    setVenue(m.venue);
    setDate(toDateInputValue(m.date.toDate()));
    setOvers(m.overs);
    setWinnerTeamId(m.result?.winnerTeamId ?? "");
    setMargin(m.result?.margin ?? "");
    setPlayerOfMatchId(m.result?.playerOfMatchId ?? "");
  }, [m]);

  const allMatchPlayers = useMemo(
    () => [...(teamA.data?.playerIds ?? []), ...(teamB.data?.playerIds ?? [])],
    [teamA.data, teamB.data],
  );

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }

  if (!m) {
    return <Typography>Match not found.</Typography>;
  }

  const handleSave = async () => {
    setSaving(true);
    try {
      await updateMatch(m.id, {
        name: name.trim(),
        venue: venue.trim(),
        date: new Date(`${date}T00:00:00`),
        overs,
        result: winnerTeamId
          ? { winnerTeamId, margin: margin.trim(), playerOfMatchId: playerOfMatchId || null }
          : null,
      });
      setEditing(false);
      setSnack({ message: "Match updated.", severity: "success" });
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to save changes.",
        severity: "error",
      });
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async () => {
    setDeleting(true);
    try {
      await deleteMatch([{ id: m.id }]);
      navigate("/admin/matches");
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to delete match.",
        severity: "error",
      });
      setDeleting(false);
      setDeleteOpen(false);
    }
  };

  return (
    <Box>
      <Breadcrumbs sx={{ mb: 2 }}>
        <Link component={RouterLink} to="/admin/matches" underline="hover">
          Matches
        </Link>
        <Typography color="text.primary">{m.name}</Typography>
      </Breadcrumbs>

      <Box sx={{ display: "flex", alignItems: "center", gap: 2, mb: 1, flexWrap: "wrap" }}>
        <Typography variant="h5">{m.name}</Typography>
        <Chip label={m.status.replace("_", " ")} color={statusColor[m.status] ?? "default"} size="small" />
        <Box sx={{ flexGrow: 1 }} />
        {!editing && (
          <Button size="small" startIcon={<EditIcon />} onClick={() => setEditing(true)}>
            Edit
          </Button>
        )}
        <Button
          size="small"
          color="error"
          startIcon={<DeleteIcon />}
          onClick={() => setDeleteOpen(true)}
        >
          Delete match
        </Button>
      </Box>

      {!editing ? (
        <Typography variant="body2" color="text.secondary" sx={{ mb: 3 }}>
          {m.venue} • {m.date?.toDate().toLocaleDateString()} • {m.overs} overs • created by{" "}
          {nameOf(m.createdBy)} on {m.createdAt?.toDate().toLocaleString() ?? "—"}
        </Typography>
      ) : (
        <Card sx={{ mb: 3 }}>
          <CardContent>
            <Typography variant="overline" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Edit match details
            </Typography>
            <Stack direction="row" spacing={2} sx={{ flexWrap: "wrap", mb: 2 }}>
              <TextField
                label="Name"
                size="small"
                value={name}
                onChange={(e) => setName(e.target.value)}
              />
              <TextField
                label="Venue"
                size="small"
                value={venue}
                onChange={(e) => setVenue(e.target.value)}
              />
              <TextField
                label="Date"
                type="date"
                size="small"
                value={date}
                onChange={(e) => setDate(e.target.value)}
                slotProps={{ inputLabel: { shrink: true } }}
              />
              <TextField
                label="Overs"
                type="number"
                size="small"
                value={overs}
                onChange={(e) => setOvers(Number(e.target.value))}
                sx={{ width: 100 }}
              />
            </Stack>
            <Typography variant="overline" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Result
            </Typography>
            <Stack direction="row" spacing={2} sx={{ flexWrap: "wrap", mb: 2 }}>
              <TextField
                select
                label="Winner"
                size="small"
                value={winnerTeamId}
                onChange={(e) => setWinnerTeamId(e.target.value)}
                sx={{ minWidth: 160 }}
              >
                <MenuItem value="">No result yet</MenuItem>
                <MenuItem value={m.teamAId}>{teamA.data?.name ?? "Team A"}</MenuItem>
                <MenuItem value={m.teamBId}>{teamB.data?.name ?? "Team B"}</MenuItem>
              </TextField>
              <TextField
                label="Margin"
                size="small"
                placeholder="e.g. won by 24 runs"
                value={margin}
                onChange={(e) => setMargin(e.target.value)}
                disabled={!winnerTeamId}
                sx={{ minWidth: 220 }}
              />
              <TextField
                select
                label="Player of the match"
                size="small"
                value={playerOfMatchId}
                onChange={(e) => setPlayerOfMatchId(e.target.value)}
                disabled={!winnerTeamId}
                sx={{ minWidth: 200 }}
              >
                <MenuItem value="">—</MenuItem>
                {allMatchPlayers.map((id) => (
                  <MenuItem key={id} value={id}>
                    {nameOf(id)}
                  </MenuItem>
                ))}
              </TextField>
            </Stack>
            <Stack direction="row" spacing={1}>
              <Button variant="contained" onClick={handleSave} disabled={saving}>
                {saving ? <CircularProgress size={18} /> : "Save"}
              </Button>
              <Button onClick={() => setEditing(false)} disabled={saving}>
                Cancel
              </Button>
            </Stack>
          </CardContent>
        </Card>
      )}

      {m.result && !editing && (
        <Card sx={{ mb: 3 }}>
          <CardContent>
            <Typography variant="overline" color="text.secondary">
              Result
            </Typography>
            <Typography variant="h6">
              {m.result.winnerTeamId === m.teamAId
                ? teamA.data?.name
                : m.result.winnerTeamId === m.teamBId
                  ? teamB.data?.name
                  : ""}{" "}
              {m.result.margin}
            </Typography>
            {m.result.playerOfMatchId && (
              <Typography variant="body2" color="text.secondary">
                Player of the match: {nameOf(m.result.playerOfMatchId)}
              </Typography>
            )}
          </CardContent>
        </Card>
      )}

      <Card sx={{ mb: 3 }}>
        <CardContent>
          <Typography variant="overline" color="text.secondary">
            Toss
          </Typography>
          <Typography variant="body1">
            {m.toss
              ? `${
                  m.toss.winnerTeamId === m.teamAId ? teamA.data?.name : teamB.data?.name
                } won the toss, chose to ${m.toss.decision}`
              : "Not tossed yet."}
          </Typography>
        </CardContent>
      </Card>

      <Box sx={{ display: "flex", gap: 3, flexWrap: "wrap", mb: 3 }}>
        <TeamRosterCard team={teamA.data} nameOf={nameOf} />
        <TeamRosterCard team={teamB.data} nameOf={nameOf} />
      </Box>

      <Card sx={{ mb: 3 }}>
        <CardContent>
          <Typography variant="overline" color="text.secondary">
            Umpire log
          </Typography>
          <TableContainer>
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>When</TableCell>
                  <TableCell>Umpire</TableCell>
                  <TableCell>Action</TableCell>
                  <TableCell>Assigned by</TableCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {umpireLog.data.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={4}>
                      <Typography variant="body2" color="text.secondary">
                        No umpire log entries yet.
                      </Typography>
                    </TableCell>
                  </TableRow>
                )}
                {umpireLog.data.map((entry) => (
                  <TableRow key={entry.id}>
                    <TableCell>{entry.assignedAt?.toDate().toLocaleString() ?? "—"}</TableCell>
                    <TableCell>{nameOf(entry.umpireId)}</TableCell>
                    <TableCell>
                      <Chip
                        label={entry.action === "initial" ? "Initial" : "Transfer"}
                        size="small"
                        color={entry.action === "initial" ? "default" : "warning"}
                      />
                    </TableCell>
                    <TableCell>{nameOf(entry.assignedBy)}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </CardContent>
      </Card>

      <Divider sx={{ mb: 3 }} />
      <Typography variant="h6" sx={{ mb: 2 }}>
        Scorecard
      </Typography>
      <Stack spacing={3}>
        <InningsScorecard
          matchId={m.id}
          inningsId={`${m.id}_1`}
          label="Innings 1"
          summary={innings1.data}
          battingTeamName={
            innings1.data?.battingTeamId === m.teamAId ? teamA.data?.name : teamB.data?.name
          }
          totalOvers={m.overs}
          squadSize={
            innings1.data?.battingTeamId === m.teamAId
              ? teamA.data?.playerIds.length ?? 11
              : teamB.data?.playerIds.length ?? 11
          }
          nameOf={nameOf}
        />
        <InningsScorecard
          matchId={m.id}
          inningsId={`${m.id}_2`}
          label="Innings 2"
          summary={innings2.data}
          battingTeamName={
            innings2.data?.battingTeamId === m.teamAId ? teamA.data?.name : teamB.data?.name
          }
          totalOvers={m.overs}
          squadSize={
            innings2.data?.battingTeamId === m.teamAId
              ? teamA.data?.playerIds.length ?? 11
              : teamB.data?.playerIds.length ?? 11
          }
          nameOf={nameOf}
        />
      </Stack>

      <Dialog open={deleteOpen} onClose={() => (!deleting ? setDeleteOpen(false) : undefined)}>
        <DialogTitle>Delete this match?</DialogTitle>
        <DialogContent>
          <DialogContentText>
            Permanently deletes "{m.name}" and its scoring data. If this match was completed,
            everyone's career stats, leaderboards, and turf dues from it are reversed too.
            This cannot be undone.
          </DialogContentText>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setDeleteOpen(false)} disabled={deleting}>
            Cancel
          </Button>
          <Button color="error" onClick={handleDelete} disabled={deleting}>
            {deleting ? <CircularProgress size={18} /> : "Delete"}
          </Button>
        </DialogActions>
      </Dialog>

      <Snackbar open={snack != null} autoHideDuration={4000} onClose={() => setSnack(null)}>
        <Alert severity={snack?.severity ?? "success"} variant="filled">
          {snack?.message}
        </Alert>
      </Snackbar>
    </Box>
  );
}

function TeamRosterCard({
  team,
  nameOf,
}: {
  team: Team | null;
  nameOf: (id: string | null | undefined) => string;
}) {
  return (
    <Card sx={{ flex: "1 1 300px" }}>
      <CardContent>
        <Typography variant="overline" color="text.secondary">
          {team?.name ?? "Team"}
        </Typography>
        {!team && (
          <Typography variant="body2" color="text.secondary">
            Loading…
          </Typography>
        )}
        {team && (
          <>
            {team.playerIds.map((id) => (
              <Box key={id} sx={{ display: "flex", gap: 1, alignItems: "center", py: 0.25 }}>
                <Typography variant="body2">{nameOf(id)}</Typography>
                {id === team.captainId && <Chip label="C" size="small" />}
                {id === team.viceCaptainId && <Chip label="VC" size="small" />}
                {id === team.wicketKeeperId && <Chip label="WK" size="small" />}
              </Box>
            ))}
          </>
        )}
      </CardContent>
    </Card>
  );
}
