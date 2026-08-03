import { useState } from "react";
import { Box, Button, Chip, Dialog, DialogContent, DialogTitle, Stack, Typography } from "@mui/material";
import type { EventInput } from "../../../lib/scoring/replayEngine";

/** The umpire's entire input surface — tap only, mirroring mobile's
 * outcome_button_grid.dart ("no typing required during scoring"). Byes/
 * leg-byes open a small 1-6 run picker since they can be worth more than
 * one run; every other button commits immediately. */
export default function OutcomeButtonGrid({
  onOutcome,
  onWicketTapped,
  disabled,
}: {
  onOutcome: (event: EventInput) => void;
  onWicketTapped: () => void;
  disabled?: boolean;
}) {
  const [extraPicker, setExtraPicker] = useState<"bye" | "leg_bye" | null>(null);

  const buttons: { label: string; color?: string; onClick: () => void }[] = [
    { label: "•", onClick: () => onOutcome({ outcome: "dot", runsOffBat: 0, extraRuns: 0, dismissal: null }) },
    ...[1, 2, 3, 5].map((n) => ({
      label: `${n}`,
      onClick: () => onOutcome({ outcome: "runs", runsOffBat: n, extraRuns: 0, dismissal: null }),
    })),
    {
      label: "4",
      color: "primary.main",
      onClick: () => onOutcome({ outcome: "runs", runsOffBat: 4, extraRuns: 0, dismissal: null }),
    },
    {
      label: "6",
      color: "secondary.main",
      onClick: () => onOutcome({ outcome: "runs", runsOffBat: 6, extraRuns: 0, dismissal: null }),
    },
    {
      label: "Wide",
      color: "warning.main",
      onClick: () => onOutcome({ outcome: "wide", runsOffBat: 0, extraRuns: 1, dismissal: null }),
    },
    {
      label: "No Ball",
      color: "warning.main",
      onClick: () => onOutcome({ outcome: "no_ball", runsOffBat: 0, extraRuns: 0, dismissal: null }),
    },
    { label: "Bye", color: "info.main", onClick: () => setExtraPicker("bye") },
    { label: "Leg Bye", color: "info.main", onClick: () => setExtraPicker("leg_bye") },
    { label: "WICKET", color: "error.main", onClick: onWicketTapped },
  ];

  return (
    <>
      <Box
        sx={{
          display: "grid",
          gridTemplateColumns: "repeat(4, 1fr)",
          gap: 1,
        }}
      >
        {buttons.map((b) => (
          <Button
            key={b.label}
            variant="outlined"
            disabled={disabled}
            onClick={b.onClick}
            sx={{
              py: 2,
              fontWeight: "bold",
              fontSize: 16,
              color: b.color,
              borderColor: b.color,
            }}
          >
            {b.label}
          </Button>
        ))}
      </Box>

      <Dialog open={extraPicker != null} onClose={() => setExtraPicker(null)}>
        <DialogTitle>
          {extraPicker === "bye" ? "Bye" : "Leg Bye"} — how many runs?
        </DialogTitle>
        <DialogContent>
          <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap", pb: 1 }}>
            {[1, 2, 3, 4, 5, 6].map((n) => (
              <Chip
                key={n}
                label={n}
                clickable
                onClick={() => {
                  onOutcome({ outcome: extraPicker!, runsOffBat: 0, extraRuns: n, dismissal: null });
                  setExtraPicker(null);
                }}
              />
            ))}
          </Stack>
          {extraPicker == null && <Typography />}
        </DialogContent>
      </Dialog>
    </>
  );
}
