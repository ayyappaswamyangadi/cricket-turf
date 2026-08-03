import { useState } from "react";
import {
  Button,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  TextField,
} from "@mui/material";
import { updateProfile, claimUsername, UsernameTakenError } from "../hooks/usePlayerProfile";
import ErrorSnackbar from "./ErrorSnackbar";
import type { Player } from "../types/firestore";

const usernamePattern = /^[a-zA-Z0-9_-]+$/;

interface CompleteProfileDialogProps {
  open: boolean;
  player: Player;
  onSaved: () => void;
  onCancel: () => void;
}

/** Mandatory gate before starting a match: prompts for whichever of
 * name/username is still unset. Reuses ProfilePage's save paths —
 * claimUsername when nickname is still unset (one-time), updateProfile
 * otherwise — so this stays consistent with self-serve profile edits. */
export default function CompleteProfileDialog({ open, player, onSaved, onCancel }: CompleteProfileDialogProps) {
  const [name, setName] = useState(player.name);
  const [username, setUsername] = useState(player.nickname);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const needsName = player.name.trim().length === 0;
  const needsUsername = player.nickname.trim().length === 0;

  const validate = (): string | null => {
    if (needsName && !name.trim()) return "Name is required.";
    if (needsUsername) {
      const trimmed = username.trim();
      if (!trimmed) return "Username is required.";
      if (trimmed.includes(" ")) return "No spaces allowed in username.";
      if (!usernamePattern.test(trimmed)) return "Username: only letters, numbers, - and _ are allowed.";
    }
    return null;
  };

  const handleSave = async () => {
    const err = validate();
    if (err) {
      setError(err);
      return;
    }
    setSaving(true);
    setError(null);
    try {
      if (needsUsername) {
        await claimUsername({
          playerId: player.id,
          username: username.trim(),
          name: name.trim(),
          mobileNumber: player.mobileNumber,
        });
      } else {
        await updateProfile({ playerId: player.id, name: name.trim(), mobileNumber: player.mobileNumber });
      }
      onSaved();
    } catch (e) {
      setError(e instanceof UsernameTakenError ? e.message : e instanceof Error ? e.message : "Failed to save profile.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onClose={onCancel}>
      <DialogTitle>Complete your profile</DialogTitle>
      <DialogContent sx={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 320, pt: "8px !important" }}>
        <DialogContentText>
          Add your name and a permanent username before starting a match.
        </DialogContentText>
        {needsName && (
          <TextField label="Name" value={name} onChange={(e) => setName(e.target.value)} autoFocus />
        )}
        {needsUsername && (
          <TextField
            label="Username"
            value={username}
            onChange={(e) => setUsername(e.target.value)}
            helperText="Letters, numbers, - and _ only. No spaces. Permanent once set."
          />
        )}
      </DialogContent>
      <DialogActions>
        <Button onClick={onCancel} disabled={saving}>
          Cancel
        </Button>
        <Button variant="contained" disabled={saving} onClick={handleSave}>
          {saving ? "Saving…" : "Save & continue"}
        </Button>
      </DialogActions>
      <ErrorSnackbar message={error} onClose={() => setError(null)} />
    </Dialog>
  );
}
