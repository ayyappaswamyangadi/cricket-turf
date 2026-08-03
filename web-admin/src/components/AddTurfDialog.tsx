import { useState } from "react";
import { Button, Dialog, DialogActions, DialogContent, DialogTitle, TextField } from "@mui/material";
import { useTurfs } from "../hooks/useTurf";
import ErrorSnackbar from "./ErrorSnackbar";

/** Any signed-in player may add a turf venue (rate edits stay admin-only,
 * see useTurf's updateRate doc comment) — shared by the admin and player
 * Turf pages plus the create-match turf picker. */
export default function AddTurfDialog({
  open,
  onClose,
  onAdded,
}: {
  open: boolean;
  onClose: () => void;
  onAdded: (turfId: string) => void;
}) {
  const { createTurf } = useTurfs();
  const [name, setName] = useState("");
  const [address, setAddress] = useState("");
  const [rate, setRate] = useState("500");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleAdd = async () => {
    if (!name.trim()) {
      setError("Turf name is required.");
      return;
    }
    setSaving(true);
    setError(null);
    try {
      const id = await createTurf({ name: name.trim(), address: address.trim() || undefined, ratePerHour: Number(rate) || 500 });
      onAdded(id);
      setName("");
      setAddress("");
      setRate("500");
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to add turf.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onClose={onClose}>
      <DialogTitle>Add turf</DialogTitle>
      <DialogContent sx={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 320, pt: 1 }}>
        <TextField label="Name" value={name} onChange={(e) => setName(e.target.value)} autoFocus />
        <TextField label="Address (optional)" value={address} onChange={(e) => setAddress(e.target.value)} />
        <TextField label="Rate per hour (₹)" type="number" value={rate} onChange={(e) => setRate(e.target.value)} />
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
