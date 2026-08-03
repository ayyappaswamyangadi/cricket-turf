import { useState, type FormEvent } from "react";
import { Navigate, Link as RouterLink } from "react-router-dom";
import {
  Alert,
  Box,
  Button,
  Container,
  Link,
  Paper,
  TextField,
  ToggleButton,
  ToggleButtonGroup,
  Typography,
} from "@mui/material";
import { useAuth } from "../hooks/useAuth";
import ErrorSnackbar from "../components/ErrorSnackbar";

type SignInMode = "password" | "otp";

export default function LoginPage() {
  const { user, role, loading, signIn, requestOtp, verifyOtp } = useAuth();
  const [mode, setMode] = useState<SignInMode>("password");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [code, setCode] = useState("");
  // Set once requestOtp succeeds — switches the form to the code-entry
  // half of the OTP flow. Reset by "Use a different email" or a mode change.
  const [otpSent, setOtpSent] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  // Where a signed-in user belongs depends on role and, for non-admins,
  // email verification — mirrors mobile's app_router.dart redirect logic.
  if (!loading && user) {
    if (role === "admin") return <Navigate to="/admin" replace />;
    if (!user.emailVerified) return <Navigate to="/verify-email" replace />;
    return <Navigate to="/" replace />;
  }

  const changeMode = (nextMode: SignInMode) => {
    setMode(nextMode);
    setOtpSent(false);
    setCode("");
    setError(null);
  };

  const handlePasswordSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await signIn(email, password);
    } catch {
      setError("Incorrect email or password.");
    } finally {
      setSubmitting(false);
    }
  };

  const handleSendCode = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await requestOtp(email);
      setOtpSent(true);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Failed to send the code.");
    } finally {
      setSubmitting(false);
    }
  };

  const handleVerifyCode = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await verifyOtp(email, code);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Incorrect or expired code.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Container maxWidth="xs" sx={{ mt: 10 }}>
      <Paper elevation={0} sx={{ p: 4, border: "1px solid", borderColor: "divider" }}>
        <Typography variant="h5" gutterBottom>
          Cricket Turf Manager
        </Typography>

        <ToggleButtonGroup
          value={mode}
          exclusive
          fullWidth
          size="small"
          sx={{ mb: 3 }}
          onChange={(_, next: SignInMode | null) => next && changeMode(next)}
        >
          <ToggleButton value="password">Password</ToggleButton>
          <ToggleButton value="otp">Email code</ToggleButton>
        </ToggleButtonGroup>

        <ErrorSnackbar message={error} onClose={() => setError(null)} />

        {mode === "password" ? (
          <Box component="form" onSubmit={handlePasswordSubmit} sx={{ display: "flex", flexDirection: "column", gap: 2 }}>
            <TextField
              label="Email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
              autoFocus
            />
            <TextField
              label="Password"
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              required
            />
            <Button type="submit" variant="contained" disabled={submitting}>
              {submitting ? "Signing in…" : "Sign in"}
            </Button>
          </Box>
        ) : !otpSent ? (
          <Box component="form" onSubmit={handleSendCode} sx={{ display: "flex", flexDirection: "column", gap: 2 }}>
            <TextField
              label="Email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
              autoFocus
            />
            <Button type="submit" variant="contained" disabled={submitting}>
              {submitting ? "Sending…" : "Send code"}
            </Button>
          </Box>
        ) : (
          <Box component="form" onSubmit={handleVerifyCode} sx={{ display: "flex", flexDirection: "column", gap: 2 }}>
            <Alert severity="success" sx={{ mb: -1 }}>
              Code sent — check your email (and spam/junk folder).
            </Alert>
            <TextField label="Email" type="email" value={email} disabled />
            <TextField
              label="6-digit code"
              value={code}
              onChange={(e) => setCode(e.target.value)}
              required
              autoFocus
              slotProps={{ htmlInput: { inputMode: "numeric", maxLength: 6 } }}
            />
            <Button type="submit" variant="contained" disabled={submitting}>
              {submitting ? "Verifying…" : "Verify & sign in"}
            </Button>
            <Box sx={{ display: "flex", justifyContent: "space-between" }}>
              <Button size="small" disabled={submitting} onClick={handleSendCode}>
                Resend code
              </Button>
              <Button size="small" disabled={submitting} onClick={() => setOtpSent(false)}>
                Use a different email
              </Button>
            </Box>
          </Box>
        )}

        <Typography variant="body2" sx={{ mt: 3, textAlign: "center" }}>
          New player? <Link component={RouterLink} to="/signup">Create an account</Link>
        </Typography>
      </Paper>
    </Container>
  );
}
