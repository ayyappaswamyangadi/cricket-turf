import { useMemo, useState, type FormEvent } from "react";
import {
  Box,
  Button,
  Chip,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  List,
  ListItem,
  ListItemText,
  MenuItem,
  Paper,
  Stack,
  Tab,
  Tabs,
  TextField,
  Typography,
} from "@mui/material";
import PersonAddOutlinedIcon from "@mui/icons-material/PersonAddOutlined";
import AddOutlinedIcon from "@mui/icons-material/AddOutlined";
import { usePlayers } from "../hooks/usePlayers";
import { useTurfs } from "../hooks/useTurf";
import { useAuth } from "../hooks/useAuth";
import { createMatch } from "../hooks/useCreateMatch";
import { createGuestPlayer } from "../hooks/useCreatePlayer";
import { displayName } from "../lib/playerName";
import { DATE_FORMAT_HINT } from "../lib/dateFormat";
import AddTurfDialog from "./AddTurfDialog";
import ErrorSnackbar from "./ErrorSnackbar";
import type { Player } from "../types/firestore";

type Side = "A" | "B";

function AddPlayerDialog({
  open,
  onClose,
  onAdded,
}: {
  open: boolean;
  onClose: () => void;
  onAdded: (id: string) => void;
}) {
  const [name, setName] = useState("");
  const [nickname, setNickname] = useState("");
  const [mobile, setMobile] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleAdd = async () => {
    if (!name.trim()) {
      setError("Name is required");
      return;
    }
    setSaving(true);
    setError(null);
    try {
      const id = await createGuestPlayer({
        name: name.trim(),
        nickname: nickname.trim(),
        mobileNumber: mobile.trim(),
      });
      onAdded(id);
      setName("");
      setNickname("");
      setMobile("");
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to add player.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onClose={onClose}>
      <DialogTitle>Add player</DialogTitle>
      <DialogContent sx={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 320, pt: 1 }}>
        <TextField label="Name" value={name} onChange={(e) => setName(e.target.value)} autoFocus />
        <TextField label="Nickname (optional)" value={nickname} onChange={(e) => setNickname(e.target.value)} />
        <TextField label="Mobile number (optional)" value={mobile} onChange={(e) => setMobile(e.target.value)} />
      </DialogContent>
      <DialogActions>
        <Button onClick={onClose}>Cancel</Button>
        <Button variant="contained" disabled={saving} onClick={handleAdd}>
          {saving ? "Adding…" : "Add"}
        </Button>
      </DialogActions>
      <ErrorSnackbar message={error} onClose={() => setError(null)} />
    </Dialog>
  );
}

function PlayerAssignmentList({
  players,
  assignedSide,
  onToggle,
}: {
  players: Player[];
  assignedSide: (id: string) => Side | undefined;
  onToggle: (id: string, side: Side) => void;
}) {
  if (players.length === 0) {
    return (
      <Typography variant="body2" color="text.secondary" sx={{ p: 2 }}>
        No players here yet.
      </Typography>
    );
  }
  return (
    <List dense sx={{ maxHeight: 320, overflow: "auto" }}>
      {players.map((p) => {
        const side = assignedSide(p.id);
        return (
          <ListItem
            key={p.id}
            secondaryAction={
              <Stack direction="row" spacing={1}>
                <Chip
                  label="A"
                  size="small"
                  color={side === "A" ? "primary" : "default"}
                  variant={side === "A" ? "filled" : "outlined"}
                  onClick={() => onToggle(p.id, "A")}
                />
                <Chip
                  label="B"
                  size="small"
                  color={side === "B" ? "secondary" : "default"}
                  variant={side === "B" ? "filled" : "outlined"}
                  onClick={() => onToggle(p.id, "B")}
                />
              </Stack>
            }
          >
            <ListItemText primary={displayName(p)} />
          </ListItem>
        );
      })}
    </List>
  );
}

function TeamRoles({
  label,
  teamName,
  onTeamNameChange,
  teamPlayers,
  captainId,
  onCaptainChange,
  viceCaptainId,
  onViceCaptainChange,
  wicketKeeperId,
  onWicketKeeperChange,
}: {
  label: string;
  teamName: string;
  onTeamNameChange: (v: string) => void;
  teamPlayers: Player[];
  captainId: string;
  onCaptainChange: (v: string) => void;
  viceCaptainId: string;
  onViceCaptainChange: (v: string) => void;
  wicketKeeperId: string;
  onWicketKeeperChange: (v: string) => void;
}) {
  return (
    <Paper variant="outlined" sx={{ p: 2 }}>
      <Typography variant="subtitle1" sx={{ mb: 1.5 }}>
        {label}
      </Typography>
      <Stack spacing={2}>
        <TextField label="Team name" size="small" value={teamName} onChange={(e) => onTeamNameChange(e.target.value)} />
        <TextField
          select
          label="Captain"
          size="small"
          value={captainId}
          onChange={(e) => onCaptainChange(e.target.value)}
          disabled={teamPlayers.length === 0}
        >
          {teamPlayers.map((p) => (
            <MenuItem key={p.id} value={p.id}>
              {displayName(p)}
            </MenuItem>
          ))}
        </TextField>
        <TextField
          select
          label="Vice-captain (optional)"
          size="small"
          value={viceCaptainId}
          onChange={(e) => onViceCaptainChange(e.target.value)}
          disabled={teamPlayers.length === 0}
        >
          <MenuItem value="">None</MenuItem>
          {teamPlayers.map((p) => (
            <MenuItem key={p.id} value={p.id}>
              {displayName(p)}
            </MenuItem>
          ))}
        </TextField>
        <TextField
          select
          label="Wicket-keeper (optional)"
          size="small"
          value={wicketKeeperId}
          onChange={(e) => onWicketKeeperChange(e.target.value)}
          disabled={teamPlayers.length === 0}
        >
          <MenuItem value="">None</MenuItem>
          {teamPlayers.map((p) => (
            <MenuItem key={p.id} value={p.id}>
              {displayName(p)}
            </MenuItem>
          ))}
        </TextField>
      </Stack>
    </Paper>
  );
}

/** Match name/date/venue/turf/overs + player-team-selection +
 * captain/VC/WK pickers — mirrors mobile's create_match_screen.dart.
 * Shared by both the player (`/matches/new`) and admin
 * (`/admin/matches/new`) routes; the caller decides where to go once the
 * match is created via `onCreated`, since the two sections land on
 * different match-detail routes. */
export default function CreateMatchForm({ onCreated }: { onCreated: (matchId: string) => void }) {
  const { user } = useAuth();
  const { data: players } = usePlayers();
  const { data: turfs } = useTurfs();

  const [name, setName] = useState("");
  const [date, setDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [venue, setVenue] = useState("");
  const [turfId, setTurfId] = useState("");
  const [overs, setOvers] = useState("8");
  const [teamAName, setTeamAName] = useState("Team A");
  const [teamBName, setTeamBName] = useState("Team B");
  const [assignment, setAssignment] = useState<Record<string, Side>>({});
  const [teamACaptainId, setTeamACaptainId] = useState("");
  const [teamAViceCaptainId, setTeamAViceCaptainId] = useState("");
  const [teamAWicketKeeperId, setTeamAWicketKeeperId] = useState("");
  const [teamBCaptainId, setTeamBCaptainId] = useState("");
  const [teamBViceCaptainId, setTeamBViceCaptainId] = useState("");
  const [teamBWicketKeeperId, setTeamBWicketKeeperId] = useState("");
  const [tab, setTab] = useState(0);
  const [addPlayerOpen, setAddPlayerOpen] = useState(false);
  const [addTurfOpen, setAddTurfOpen] = useState(false);
  const [recentlyAdded, setRecentlyAdded] = useState<string[]>([]);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const activePlayers = useMemo(() => players.filter((p) => p.isActive), [players]);
  const orderedPlayers = useMemo(() => {
    const byId = new Map(activePlayers.map((p) => [p.id, p]));
    const ordered = recentlyAdded.map((id) => byId.get(id)).filter((p): p is Player => !!p);
    const rest = activePlayers.filter((p) => !recentlyAdded.includes(p.id));
    return [...ordered, ...rest];
  }, [activePlayers, recentlyAdded]);

  const teamAPlayers = orderedPlayers.filter((p) => assignment[p.id] === "A");
  const teamBPlayers = orderedPlayers.filter((p) => assignment[p.id] === "B");

  const toggleAssignment = (id: string, side: Side) => {
    setAssignment((prev) => {
      const next = { ...prev };
      if (next[id] === side) delete next[id];
      else next[id] = side;
      return next;
    });
  };

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);

    if (!name.trim() || !venue.trim()) {
      setError("Match name and venue are required.");
      return;
    }
    if (!turfId) {
      setError("Select a turf.");
      return;
    }
    const oversNum = Number(overs);
    if (!Number.isFinite(oversNum) || oversNum <= 0) {
      setError("Enter a valid over count.");
      return;
    }
    if (teamAPlayers.length === 0 || teamBPlayers.length === 0 || !teamACaptainId || !teamBCaptainId) {
      setError("Both teams need at least one player and a captain.");
      return;
    }
    if (teamAPlayers.length !== teamBPlayers.length) {
      setError("Both teams must have the same number of players.");
      return;
    }
    if (!user) return;

    setSubmitting(true);
    try {
      const matchId = await createMatch({
        name: name.trim(),
        date: new Date(date),
        venue: venue.trim(),
        turfId,
        overs: oversNum,
        teamAName: teamAName.trim(),
        teamAPlayerIds: teamAPlayers.map((p) => p.id),
        teamACaptainId,
        teamAViceCaptainId: teamAViceCaptainId || null,
        teamAWicketKeeperId: teamAWicketKeeperId || null,
        teamBName: teamBName.trim(),
        teamBPlayerIds: teamBPlayers.map((p) => p.id),
        teamBCaptainId,
        teamBViceCaptainId: teamBViceCaptainId || null,
        teamBWicketKeeperId: teamBWicketKeeperId || null,
        createdBy: user.uid,
      });
      onCreated(matchId);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Failed to create match.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Box component="form" onSubmit={handleSubmit} sx={{ display: "flex", flexDirection: "column", gap: 3, maxWidth: 720 }}>
      <Typography variant="h5">New match</Typography>
      <ErrorSnackbar message={error} onClose={() => setError(null)} />

      <Stack spacing={2}>
        <TextField label="Match name" value={name} onChange={(e) => setName(e.target.value)} required />
        <TextField
          label={`Date ${DATE_FORMAT_HINT}`}
          type="date"
          value={date}
          onChange={(e) => setDate(e.target.value)}
          slotProps={{ inputLabel: { shrink: true } }}
        />
        <TextField label="Venue" value={venue} onChange={(e) => setVenue(e.target.value)} required />
        <Stack direction="row" spacing={1} sx={{ alignItems: "flex-start" }}>
          <TextField
            select
            label="Turf"
            value={turfId}
            onChange={(e) => setTurfId(e.target.value)}
            helperText={turfs.length === 0 ? "No turfs yet — add one." : undefined}
            fullWidth
          >
            {turfs.map((t) => (
              <MenuItem key={t.id} value={t.id}>
                {t.name} (₹{t.ratePerHour}/hr)
              </MenuItem>
            ))}
          </TextField>
          <Button
            variant="outlined"
            startIcon={<AddOutlinedIcon />}
            onClick={() => setAddTurfOpen(true)}
            sx={{ flexShrink: 0, mt: 0.5 }}
          >
            Add turf
          </Button>
        </Stack>
        <TextField
          label="Overs"
          type="number"
          value={overs}
          onChange={(e) => setOvers(e.target.value)}
          slotProps={{ htmlInput: { min: 1 } }}
        />
      </Stack>

      <Box>
        <Stack direction="row" sx={{ justifyContent: "space-between", alignItems: "center", mb: 1 }}>
          <Typography variant="subtitle1">Select players</Typography>
          <Button size="small" startIcon={<PersonAddOutlinedIcon />} onClick={() => setAddPlayerOpen(true)}>
            Add player
          </Button>
        </Stack>
        <Paper variant="outlined">
          <Tabs value={tab} onChange={(_, v) => setTab(v)} variant="fullWidth">
            <Tab label="All" />
            <Tab label={`Team A (${teamAPlayers.length})`} />
            <Tab label={`Team B (${teamBPlayers.length})`} />
          </Tabs>
          {tab === 0 && (
            <PlayerAssignmentList players={orderedPlayers} assignedSide={(id) => assignment[id]} onToggle={toggleAssignment} />
          )}
          {tab === 1 && (
            <PlayerAssignmentList players={teamAPlayers} assignedSide={(id) => assignment[id]} onToggle={toggleAssignment} />
          )}
          {tab === 2 && (
            <PlayerAssignmentList players={teamBPlayers} assignedSide={(id) => assignment[id]} onToggle={toggleAssignment} />
          )}
        </Paper>
      </Box>

      <Stack direction={{ xs: "column", md: "row" }} spacing={2}>
        <Box sx={{ flex: 1 }}>
          <TeamRoles
            label="Team A"
            teamName={teamAName}
            onTeamNameChange={setTeamAName}
            teamPlayers={teamAPlayers}
            captainId={teamACaptainId}
            onCaptainChange={setTeamACaptainId}
            viceCaptainId={teamAViceCaptainId}
            onViceCaptainChange={setTeamAViceCaptainId}
            wicketKeeperId={teamAWicketKeeperId}
            onWicketKeeperChange={setTeamAWicketKeeperId}
          />
        </Box>
        <Box sx={{ flex: 1 }}>
          <TeamRoles
            label="Team B"
            teamName={teamBName}
            onTeamNameChange={setTeamBName}
            teamPlayers={teamBPlayers}
            captainId={teamBCaptainId}
            onCaptainChange={setTeamBCaptainId}
            viceCaptainId={teamBViceCaptainId}
            onViceCaptainChange={setTeamBViceCaptainId}
            wicketKeeperId={teamBWicketKeeperId}
            onWicketKeeperChange={setTeamBWicketKeeperId}
          />
        </Box>
      </Stack>

      <Button type="submit" variant="contained" size="large" disabled={submitting}>
        {submitting ? "Creating…" : "Create match"}
      </Button>

      <AddPlayerDialog
        open={addPlayerOpen}
        onClose={() => setAddPlayerOpen(false)}
        onAdded={(id) => setRecentlyAdded((prev) => [id, ...prev])}
      />
      <AddTurfDialog open={addTurfOpen} onClose={() => setAddTurfOpen(false)} onAdded={(id) => setTurfId(id)} />
    </Box>
  );
}
