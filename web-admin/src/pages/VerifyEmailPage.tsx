import { useState } from "react";
import { Navigate, useNavigate } from "react-router-dom";
import {
  Box,
  Button,
  Container,
  Paper,
  Snackbar,
  Alert,
  Typography,
} from "@mui/material";
import MarkEmailUnreadOutlinedIcon from "@mui/icons-material/MarkEmailUnreadOutlined";
import { useAuth } from "../hooks/useAuth";

/** Shown while a signed-in non-admin's email isn't verified yet — mirrors
 * mobile's VerifyEmailScreen. Firebase doesn't push emailVerified changes
 * automatically when the link is clicked elsewhere, so "I've verified"
 * explicitly reloads the user via refreshUser(). */
export default function VerifyEmailPage() {
  const { user, loading, resendVerification, refreshUser, signOut } = useAuth();
  const navigate = useNavigate();
  const [checking, setChecking] = useState(false);
  const [resending, setResending] = useState(false);
  const [notYetVerified, setNotYetVerified] = useState(false);
  const [resent, setResent] = useState(false);

  if (!loading && !user) {
    return <Navigate to="/login" replace />;
  }
  if (!loading && user?.emailVerified) {
    return <Navigate to="/" replace />;
  }

  const handleCheckVerified = async () => {
    setChecking(true);
    setNotYetVerified(false);
    const refreshed = await refreshUser();
    setChecking(false);
    if (refreshed?.emailVerified) {
      navigate("/");
    } else {
      setNotYetVerified(true);
    }
  };

  const handleResend = async () => {
    setResending(true);
    try {
      await resendVerification();
      setResent(true);
    } finally {
      setResending(false);
    }
  };

  return (
    <Container maxWidth="xs" sx={{ mt: 10 }}>
      <Paper elevation={0} sx={{ p: 4, border: "1px solid", borderColor: "divider", textAlign: "center" }}>
        <MarkEmailUnreadOutlinedIcon sx={{ fontSize: 56, color: "text.secondary" }} />
        <Typography variant="h6" sx={{ mt: 2 }}>
          We sent a verification link to{user?.email ? ` ${user.email}` : " your email"}.
        </Typography>
        <Typography variant="body2" color="text.secondary" sx={{ mt: 1 }}>
          Tap the link, then come back and continue below. Don't see it?
          Check your spam/junk folder.
        </Typography>
        <Box sx={{ mt: 4, display: "flex", flexDirection: "column", gap: 1.5 }}>
          <Button variant="contained" disabled={checking} onClick={handleCheckVerified}>
            {checking ? "Checking…" : "I've verified — continue"}
          </Button>
          <Button variant="text" disabled={resending} onClick={handleResend}>
            {resending ? "Sending…" : "Resend email"}
          </Button>
          <Button variant="text" color="inherit" onClick={() => signOut()}>
            Sign out
          </Button>
        </Box>
      </Paper>
      <Snackbar
        open={notYetVerified}
        autoHideDuration={5000}
        onClose={() => setNotYetVerified(false)}
        anchorOrigin={{ vertical: "top", horizontal: "center" }}
      >
        <Alert severity="warning" variant="filled">
          Not verified yet — check your inbox (and spam folder).
        </Alert>
      </Snackbar>
      <Snackbar
        open={resent}
        autoHideDuration={5000}
        onClose={() => setResent(false)}
        anchorOrigin={{ vertical: "top", horizontal: "center" }}
      >
        <Alert severity="success" variant="filled">
          Verification email sent — check spam/junk if it doesn't show up.
        </Alert>
      </Snackbar>
    </Container>
  );
}
