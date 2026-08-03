import { Alert, Snackbar } from "@mui/material";

/** Error toast anchored to the top of the viewport so it stays visible
 * regardless of scroll position — an inline `<Alert>` at the top of a
 * long form (or a default bottom-anchored Snackbar hidden behind fixed
 * bottom controls) can go unseen. Used for every error across the app. */
export default function ErrorSnackbar({
  message,
  onClose,
  autoHideDuration = 6000,
}: {
  message: string | null;
  onClose: () => void;
  autoHideDuration?: number | null;
}) {
  return (
    <Snackbar
      open={message != null}
      autoHideDuration={autoHideDuration}
      onClose={onClose}
      anchorOrigin={{ vertical: "top", horizontal: "center" }}
    >
      <Alert severity="error" variant="filled" onClose={onClose} sx={{ width: "100%" }}>
        {message}
      </Alert>
    </Snackbar>
  );
}
