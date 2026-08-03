import { useState, type FormEvent } from "react";
import {
  Alert,
  Box,
  Button,
  Card,
  CardContent,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  Link,
  Snackbar,
  Stack,
  TextField,
  Typography,
} from "@mui/material";
import { Link as RouterLink } from "react-router-dom";
import { useCurrentPlayer } from "../../hooks/useCurrentPlayer";
import { updateProfile, claimUsername, UsernameTakenError } from "../../hooks/usePlayerProfile";
import { useAuth } from "../../hooks/useAuth";
import { playerRoutes } from "../../routes";
import ErrorSnackbar from "../../components/ErrorSnackbar";

const usernamePattern = /^[a-zA-Z0-9_-]+$/;

function StatTile({ label, value }: { label: string; value: string | number }) {
  return (
    <Box sx={{ minWidth: 80 }}>
      <Typography variant="subtitle1">{value}</Typography>
      <Typography variant="body2" color="text.secondary">
        {label}
      </Typography>
    </Box>
  );
}

/** The signed-in player's own profile: editable name/nickname/mobile
 * (nickname/username can only ever be set once), career stats, and a
 * link to full betting history — mirrors mobile's profile_screen.dart
 * minus the admin-only "Manage players" link. */
export default function ProfilePage() {
  const { data: player, loading } = useCurrentPlayer();
  const { user, signOut } = useAuth();

  const [name, setName] = useState<string | null>(null);
  const [username, setUsername] = useState<string | null>(null);
  const [mobile, setMobile] = useState<string | null>(null);
  const [usernameError, setUsernameError] = useState<string | null>(null);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!player || !user) {
    return <Typography>Profile not found yet.</Typography>;
  }

  const nameValue = name ?? player.name;
  const usernameValue = username ?? player.nickname;
  const mobileValue = mobile ?? player.mobileNumber;
  const usernameLocked = player.nickname.length > 0;

  const validateUsername = (value: string): string | null => {
    if (usernameLocked) return null;
    const trimmed = value.trim();
    if (!trimmed) return null;
    if (trimmed.includes(" ")) return "No spaces allowed";
    if (!usernamePattern.test(trimmed)) return "Only letters, numbers, - and _ are allowed";
    return null;
  };

  const doSave = async () => {
    setSaving(true);
    setError(null);
    try {
      const isClaiming = !usernameLocked && usernameValue.trim().length > 0;
      if (isClaiming) {
        await claimUsername({
          playerId: player.id,
          username: usernameValue.trim(),
          name: nameValue.trim(),
          mobileNumber: mobileValue.trim(),
        });
      } else {
        await updateProfile({ playerId: player.id, name: nameValue.trim(), mobileNumber: mobileValue.trim() });
      }
      setSaved(true);
    } catch (e) {
      if (e instanceof UsernameTakenError) {
        setError(e.message);
      } else {
        setError(e instanceof Error ? e.message : "Failed to save profile.");
      }
    } finally {
      setSaving(false);
    }
  };

  const handleSubmit = (e: FormEvent) => {
    e.preventDefault();
    const err = validateUsername(usernameValue);
    setUsernameError(err);
    if (err) return;

    const isClaiming = !usernameLocked && usernameValue.trim().length > 0;
    if (isClaiming) {
      setConfirmOpen(true);
    } else {
      doSave();
    }
  };

  const stats = player.stats;

  return (
    <Box sx={{ maxWidth: 520 }}>
      <Box component="form" onSubmit={handleSubmit} sx={{ display: "flex", flexDirection: "column", gap: 2 }}>
        <ErrorSnackbar message={error} onClose={() => setError(null)} />
        <TextField label="Name" value={nameValue} onChange={(e) => setName(e.target.value)} />
        <TextField
          label="Username"
          value={usernameValue}
          onChange={(e) => setUsername(e.target.value)}
          disabled={usernameLocked}
          error={!!usernameError}
          helperText={
            usernameError ??
            (usernameLocked
              ? "Permanent — set once and can't be changed."
              : "Letters, numbers, - and _ only. No spaces. Permanent once set.")
          }
        />
        <TextField
          label="Mobile number (optional)"
          value={mobileValue}
          onChange={(e) => setMobile(e.target.value)}
          helperText="Only used so an admin can reach you if needed."
        />
        <Button type="submit" variant="contained" disabled={saving}>
          {saving ? "Saving…" : "Save"}
        </Button>
      </Box>

      <Card variant="outlined" sx={{ mt: 3 }}>
        <CardContent>
          <Typography variant="subtitle1" sx={{ mb: 1.5 }}>
            Career stats
          </Typography>
          <Stack direction="row" spacing={3} useFlexGap sx={{ flexWrap: "wrap" }}>
            <StatTile label="Matches" value={stats.totalMatches} />
            <StatTile label="Won" value={stats.matchesWon} />
            <StatTile label="Runs" value={stats.runs} />
            <StatTile label="Highest" value={stats.highestScore} />
            <StatTile label="SR" value={stats.strikeRate.toFixed(1)} />
            <StatTile label="Wickets" value={stats.wickets} />
            <StatTile label="Economy" value={stats.economy.toFixed(1)} />
            <StatTile label="Catches" value={stats.catches} />
            <StatTile label="MVPs" value={stats.playerOfMatchCount} />
          </Stack>
        </CardContent>
      </Card>

      <Typography variant="body2" sx={{ mt: 3 }}>
        <Link component={RouterLink} to={playerRoutes.betting}>
          View betting history
        </Link>
      </Typography>

      <Button sx={{ mt: 3 }} variant="outlined" color="inherit" onClick={() => signOut()}>
        Sign out
      </Button>

      <Dialog open={confirmOpen} onClose={() => setConfirmOpen(false)}>
        <DialogTitle>Confirm your username</DialogTitle>
        <DialogContent>
          <DialogContentText>
            "{usernameValue.trim()}" will be your permanent username — you'll see it everywhere you
            appear, and it cannot be changed later. Choose wisely.
          </DialogContentText>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setConfirmOpen(false)}>Cancel</Button>
          <Button
            variant="contained"
            onClick={() => {
              setConfirmOpen(false);
              doSave();
            }}
          >
            Confirm
          </Button>
        </DialogActions>
      </Dialog>

      <Snackbar
        open={saved}
        autoHideDuration={4000}
        onClose={() => setSaved(false)}
        anchorOrigin={{ vertical: "top", horizontal: "center" }}
      >
        <Alert severity="success" variant="filled">
          Profile saved
        </Alert>
      </Snackbar>
    </Box>
  );
}
