import { Avatar, Box, List, ListItem, ListItemAvatar, ListItemText, Typography } from "@mui/material";
import StadiumOutlinedIcon from "@mui/icons-material/StadiumOutlined";
import { useTurfs } from "../../hooks/useTurf";

/** Read-only list of turf venues — mirrors mobile's turf_screen.dart
 * non-admin branch (no "Add turf" action here). */
export default function TurfPage() {
  const { data: turfs, loading } = useTurfs();

  if (!loading && turfs.length === 0) {
    return (
      <Typography variant="body2" color="text.secondary">
        No turfs added yet.
      </Typography>
    );
  }

  return (
    <Box>
      <Typography variant="h6" sx={{ mb: 1 }}>
        Turf venues
      </Typography>
      <List>
        {turfs.map((t) => (
          <ListItem key={t.id} divider>
            <ListItemAvatar>
              <Avatar>
                <StadiumOutlinedIcon />
              </Avatar>
            </ListItemAvatar>
            <ListItemText primary={t.name} secondary={t.address ?? undefined} />
            <Typography variant="body2">₹{t.ratePerHour}/hr</Typography>
          </ListItem>
        ))}
      </List>
    </Box>
  );
}
