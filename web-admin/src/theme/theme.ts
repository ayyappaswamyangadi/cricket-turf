import { createTheme } from "@mui/material/styles";

// Same seed color family as the Flutter app's AppTheme (core/theme/app_colors.dart)
// so the admin dashboard and mobile app read as one product.
const seed = "#2E7D32";

export const lightTheme = createTheme({
  palette: {
    mode: "light",
    primary: { main: seed },
  },
  shape: { borderRadius: 10 },
});

export const darkTheme = createTheme({
  palette: {
    mode: "dark",
    primary: { main: "#66BB6A" },
  },
  shape: { borderRadius: 10 },
});
