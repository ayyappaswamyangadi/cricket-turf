import { Avatar, Stack, Typography } from "@mui/material";
import type { Delivery } from "../../../types/firestore";

/** Renders one over's deliveries (including rebowls) as a row of small
 * chips — mirrors mobile's current_over_strip.dart. Dot/runs balls are
 * tappable (to correct a mis-tapped value) when `onTapBall` is given —
 * wides/no-balls/byes/leg byes/wickets aren't editable this way, see
 * replayWithCorrectedRuns's doc for why. */
export default function CurrentOverStrip({
  deliveries,
  onTapBall,
}: {
  deliveries: Delivery[];
  onTapBall?: (d: Delivery) => void;
}) {
  if (deliveries.length === 0) {
    return <Typography color="text.secondary">New over</Typography>;
  }

  const isEditable = (d: Delivery) => d.outcome === "dot" || d.outcome === "runs";
  const labelFor = (d: Delivery) => {
    switch (d.outcome) {
      case "dot":
        return "•";
      case "runs":
        return `${d.runsOffBat}`;
      case "wide":
        return "Wd";
      case "no_ball":
        return "Nb";
      case "bye":
        return `B${d.extraRuns}`;
      case "leg_bye":
        return `Lb${d.extraRuns}`;
      case "wicket":
        return "W";
    }
  };
  const colorFor = (d: Delivery) => {
    if (d.dismissal) return "error.main";
    if (d.runsOffBat === 4 || d.runsOffBat === 6) return "primary.main";
    return "text.secondary";
  };

  return (
    <Stack direction="row" spacing={1} sx={{ flexWrap: "wrap", rowGap: 1 }}>
      {deliveries.map((d) => {
        const editable = onTapBall != null && isEditable(d);
        return (
          <Avatar
            key={`${d.overNumber}_${d.ballInOverSeq}_${d.rebowlSeq}`}
            onClick={() => editable && onTapBall!(d)}
            sx={{
              width: 32,
              height: 32,
              fontSize: 12,
              fontWeight: "bold",
              color: colorFor(d),
              bgcolor: "action.hover",
              cursor: editable ? "pointer" : "default",
            }}
          >
            {labelFor(d)}
          </Avatar>
        );
      })}
    </Stack>
  );
}
