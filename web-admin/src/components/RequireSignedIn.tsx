import { Navigate, Outlet } from "react-router-dom";
import { Box, CircularProgress } from "@mui/material";
import { useAuth } from "../hooks/useAuth";

/** Auth-only route guard (no role check) — used for the toss/live-scoring
 * routes, which both admin and player/umpire accounts need to reach and
 * which therefore can't live inside AppLayout or PlayerLayout (each of
 * those redirects the *other* role away). Client-side gating is only a
 * UX nicety here regardless — firestore.rules is what actually enforces
 * who can write, same split as AppLayout's own doc comment. */
export function RequireSignedIn() {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 10 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!user) return <Navigate to="/login" replace />;

  return (
    <Box sx={{ p: 3, maxWidth: 900, mx: "auto" }}>
      <Outlet />
    </Box>
  );
}
