import { useState } from "react";
import { Chip, Dialog, DialogActions, DialogContent, DialogTitle, List, ListItemButton, ListItemText, Stack, Button } from "@mui/material";
import { displayName } from "../../../lib/playerName";
import type { DismissalType, Player } from "../../../types/firestore";

export interface WicketDialogResult {
  dismissal: { type: DismissalType; playerOutId: string; fielderId: string | null; newBatsmanId: string | null };
  runsOffBat: number;
}

const dismissalLabels: Record<DismissalType, string> = {
  bowled: "Bowled",
  caught: "Caught",
  lbw: "LBW",
  run_out: "Run Out",
  stumped: "Stumped",
  hit_wicket: "Hit Wicket",
  retired_hurt: "Retired Hurt",
};

type Step = "type" | "outPlayer" | "fielder" | "newBatsman" | "runOutRuns";

/** Sequential tap-only flow: dismissal type -> out player -> (fielder, if
 * caught/run-out) -> new batsman (if any remain) -> (runs completed, if a
 * run out) -> done — mirrors mobile's wicket_dialog.dart. */
export default function WicketDialog({
  open,
  onClose,
  onConfirm,
  striker,
  nonStriker,
  bowlingTeamPlayers,
  availableNewBatsmen,
}: {
  open: boolean;
  onClose: () => void;
  onConfirm: (result: WicketDialogResult) => void;
  striker: Player;
  nonStriker: Player;
  bowlingTeamPlayers: Player[];
  availableNewBatsmen: Player[];
}) {
  const [step, setStep] = useState<Step>("type");
  const [type, setType] = useState<DismissalType | null>(null);
  const [outPlayer, setOutPlayer] = useState<Player | null>(null);
  const [fielder, setFielder] = useState<Player | null>(null);
  const [newBatsman, setNewBatsman] = useState<Player | null>(null);

  const reset = () => {
    setStep("type");
    setType(null);
    setOutPlayer(null);
    setFielder(null);
    setNewBatsman(null);
  };

  const needsFielder = (t: DismissalType) => t === "caught" || t === "run_out";

  const goToNewBatsmanOrBeyond = (dismissalType: DismissalType) => {
    if (availableNewBatsmen.length > 0) {
      setStep("newBatsman");
    } else {
      afterNewBatsmanStep(dismissalType, null);
    }
  };

  const afterNewBatsmanStep = (dismissalType: DismissalType, batsman: Player | null) => {
    if (dismissalType === "run_out") {
      setStep("runOutRuns");
    } else {
      finish(dismissalType, batsman, 0);
    }
  };

  const finish = (dismissalType: DismissalType, batsman: Player | null, runsOffBat: number) => {
    if (!outPlayer) return;
    onConfirm({
      dismissal: {
        type: dismissalType,
        playerOutId: outPlayer.id,
        fielderId: fielder?.id ?? null,
        newBatsmanId: batsman?.id ?? null,
      },
      runsOffBat,
    });
    reset();
  };

  const handleClose = () => {
    reset();
    onClose();
  };

  return (
    <Dialog open={open} onClose={handleClose}>
      <DialogTitle>
        {step === "type" && "How was the batter out?"}
        {step === "outPlayer" && "Who is out?"}
        {step === "fielder" && "Fielder?"}
        {step === "newBatsman" && "New batsman"}
        {step === "runOutRuns" && "Runs completed before the run out?"}
      </DialogTitle>
      <DialogContent sx={{ width: 320 }}>
        {step === "type" && (
          <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap" }}>
            {(Object.keys(dismissalLabels) as DismissalType[]).map((t) => (
              <Chip
                key={t}
                label={dismissalLabels[t]}
                clickable
                onClick={() => {
                  setType(t);
                  setStep("outPlayer");
                }}
              />
            ))}
          </Stack>
        )}
        {step === "outPlayer" && (
          <List dense>
            {[striker, nonStriker].map((p) => (
              <ListItemButton
                key={p.id}
                onClick={() => {
                  setOutPlayer(p);
                  if (type && needsFielder(type)) setStep("fielder");
                  else if (type) goToNewBatsmanOrBeyond(type);
                }}
              >
                <ListItemText primary={displayName(p)} />
              </ListItemButton>
            ))}
          </List>
        )}
        {step === "fielder" && (
          <List dense sx={{ maxHeight: 300, overflow: "auto" }}>
            {bowlingTeamPlayers.map((p) => (
              <ListItemButton
                key={p.id}
                onClick={() => {
                  setFielder(p);
                  if (type) goToNewBatsmanOrBeyond(type);
                }}
              >
                <ListItemText primary={displayName(p)} />
              </ListItemButton>
            ))}
          </List>
        )}
        {step === "newBatsman" && (
          <List dense sx={{ maxHeight: 300, overflow: "auto" }}>
            {availableNewBatsmen.map((p) => (
              <ListItemButton
                key={p.id}
                onClick={() => {
                  setNewBatsman(p);
                  if (type) afterNewBatsmanStep(type, p);
                }}
              >
                <ListItemText primary={displayName(p)} />
              </ListItemButton>
            ))}
          </List>
        )}
        {step === "runOutRuns" && (
          <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap" }}>
            {[0, 1, 2, 3, 4, 5, 6].map((n) => (
              <Chip key={n} label={n} clickable onClick={() => type && finish(type, newBatsman, n)} />
            ))}
          </Stack>
        )}
      </DialogContent>
      <DialogActions>
        <Button onClick={handleClose}>Cancel</Button>
      </DialogActions>
    </Dialog>
  );
}
