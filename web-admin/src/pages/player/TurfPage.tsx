import { useState } from "react";
import { Avatar, Box, Button, List, ListItem, ListItemAvatar, ListItemText, Typography } from "@mui/material";
import StadiumOutlinedIcon from "@mui/icons-material/StadiumOutlined";
import { useTurfs } from "../../hooks/useTurf";
import AddTurfDialog from "../../components/AddTurfDialog";

/** List of turf venues, with an "Add turf" action available to any
 * signed-in player — mirrors mobile's turf_screen.dart, where the FAB
 * is likewise open to everyone (rate edits stay admin-only). */
export default function TurfPage() {
  const { data: turfs, loading } = useTurfs();
  const [addOpen, setAddOpen] = useState(false);

  return (
    <Box>
      <Box sx={{ display: "flex", justifyContent: "space-between", alignItems: "center", mb: 1 }}>
        <Typography variant="h6">Turf venues</Typography>
        <Button size="small" onClick={() => setAddOpen(true)}>
          Add turf
        </Button>
      </Box>

      {!loading && turfs.length === 0 && (
        <Typography variant="body2" color="text.secondary">
          No turfs added yet.
        </Typography>
      )}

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

      <AddTurfDialog open={addOpen} onClose={() => setAddOpen(false)} onAdded={() => {}} />
    </Box>
  );
}
