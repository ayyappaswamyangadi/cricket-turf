import { useNavigate } from "react-router-dom";
import { Box, CircularProgress } from "@mui/material";
import CreateMatchForm from "../../components/CreateMatchForm";
import CompleteProfileDialog from "../../components/CompleteProfileDialog";
import { useCurrentPlayer } from "../../hooks/useCurrentPlayer";
import { isProfileComplete } from "../../lib/profileComplete";
import { playerRoutes } from "../../routes";

/** Gate before a player can create a match: a name and permanent
 * username must be set first (both default to "" from the
 * onUserCreate auth trigger), same rule as the "Start toss" gate. */
export default function CreateMatchPage() {
  const navigate = useNavigate();
  const { data: currentPlayer, loading } = useCurrentPlayer();

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }

  if (currentPlayer && !isProfileComplete(currentPlayer)) {
    return (
      <CompleteProfileDialog
        open
        player={currentPlayer}
        onCancel={() => navigate(playerRoutes.matches)}
        onSaved={() => {}}
      />
    );
  }

  return (
    <CreateMatchForm onCreated={(matchId) => navigate(playerRoutes.matchDetail(matchId), { replace: true })} />
  );
}
