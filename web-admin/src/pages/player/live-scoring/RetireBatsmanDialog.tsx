import { useState } from "react";
import { Button, Dialog, DialogActions, DialogContent, DialogTitle, List, ListItemButton, ListItemText } from "@mui/material";
import { displayName } from "../../../lib/playerName";
import type { Player } from "../../../types/firestore";

export interface RetireBatsmanDialogResult {
  outgoingId: string;
  incomingId: string;
}

/** Injury/emergency substitution — two-step tap-only flow: who's leaving
 * -> who replaces them. Mirrors mobile's retire_batsman_dialog.dart. */
export default function RetireBatsmanDialog({
  open,
  onClose,
  onConfirm,
  striker,
  nonStriker,
  availableReplacements,
}: {
  open: boolean;
  onClose: () => void;
  onConfirm: (result: RetireBatsmanDialogResult) => void;
  striker: Player;
  nonStriker: Player;
  availableReplacements: Player[];
}) {
  const [outgoing, setOutgoing] = useState<Player | null>(null);

  const handleClose = () => {
    setOutgoing(null);
    onClose();
  };

  return (
    <Dialog open={open} onClose={handleClose}>
      <DialogTitle>{outgoing ? "Who is replacing them?" : "Who is leaving the crease?"}</DialogTitle>
      <DialogContent sx={{ width: 320, maxHeight: 300, overflow: "auto" }}>
        <List dense>
          {(outgoing ? availableReplacements : [striker, nonStriker]).map((p) => (
            <ListItemButton
              key={p.id}
              onClick={() => {
                if (!outgoing) {
                  setOutgoing(p);
                } else {
                  onConfirm({ outgoingId: outgoing.id, incomingId: p.id });
                  setOutgoing(null);
                }
              }}
            >
              <ListItemText primary={displayName(p)} />
            </ListItemButton>
          ))}
        </List>
      </DialogContent>
      <DialogActions>
        <Button onClick={handleClose}>Cancel</Button>
      </DialogActions>
    </Dialog>
  );
}
