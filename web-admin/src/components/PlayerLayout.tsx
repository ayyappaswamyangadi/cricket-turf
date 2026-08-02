import { useState } from "react";
import { Navigate, NavLink, Outlet } from "react-router-dom";
import {
  AppBar,
  Badge,
  Box,
  CircularProgress,
  Divider,
  Drawer,
  IconButton,
  List,
  ListItemButton,
  ListItemIcon,
  ListItemText,
  Toolbar,
  Tooltip,
  Typography,
} from "@mui/material";
import MenuIcon from "@mui/icons-material/Menu";
import HomeIcon from "@mui/icons-material/HomeOutlined";
import SportsCricketIcon from "@mui/icons-material/SportsCricketOutlined";
import BarChartIcon from "@mui/icons-material/BarChartOutlined";
import StadiumIcon from "@mui/icons-material/StadiumOutlined";
import PersonIcon from "@mui/icons-material/PersonOutlined";
import NotificationsIcon from "@mui/icons-material/NotificationsOutlined";
import LogoutIcon from "@mui/icons-material/LogoutOutlined";
import { useNavigate } from "react-router-dom";
import { useAuth } from "../hooks/useAuth";
import { useUnreadNotificationCount } from "../hooks/useNotifications";
import { adminHome } from "../routes";

const drawerWidth = 220;

const navItems = [
  { to: "/", label: "Home", icon: <HomeIcon /> },
  { to: "/matches", label: "Matches", icon: <SportsCricketIcon /> },
  { to: "/statistics", label: "Statistics", icon: <BarChartIcon /> },
  { to: "/turf", label: "Turf", icon: <StadiumIcon /> },
  { to: "/profile", label: "Profile", icon: <PersonIcon /> },
];

/** Player/umpire-facing shell — same drawer/AppBar visual pattern as
 * AppLayout.tsx (admin's), gated the opposite way: signed-in non-admin
 * only, with an emailVerified gate admin accounts were never subject to
 * (see useAuth.tsx's signUp doc comment). */
export default function PlayerLayout() {
  const { user, role, loading, signOut } = useAuth();
  const navigate = useNavigate();
  const [mobileOpen, setMobileOpen] = useState(false);
  const { count: unreadCount } = useUnreadNotificationCount();

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 10 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!user) return <Navigate to="/login" replace />;
  if (role === "admin") return <Navigate to={adminHome} replace />;
  if (!user.emailVerified) return <Navigate to="/verify-email" replace />;

  const drawer = (
    <Box>
      <Toolbar>
        <Typography variant="subtitle1" sx={{ fontWeight: 600 }}>
          Cricket Turf Manager
        </Typography>
      </Toolbar>
      <Divider />
      <List>
        {navItems.map((item) => (
          <ListItemButton
            key={item.to}
            component={NavLink}
            to={item.to}
            end
            sx={{ "&.active": { bgcolor: "action.selected", fontWeight: 600 } }}
          >
            <ListItemIcon>{item.icon}</ListItemIcon>
            <ListItemText primary={item.label} />
          </ListItemButton>
        ))}
      </List>
      <Divider />
      <List>
        <ListItemButton onClick={() => signOut()}>
          <ListItemIcon>
            <LogoutIcon />
          </ListItemIcon>
          <ListItemText primary="Sign out" />
        </ListItemButton>
      </List>
    </Box>
  );

  return (
    <Box sx={{ display: "flex" }}>
      <AppBar
        position="fixed"
        color="inherit"
        elevation={0}
        sx={{
          width: { sm: `calc(100% - ${drawerWidth}px)` },
          ml: { sm: `${drawerWidth}px` },
          borderBottom: "1px solid",
          borderColor: "divider",
        }}
      >
        <Toolbar sx={{ justifyContent: "space-between" }}>
          <Box sx={{ display: "flex", alignItems: "center" }}>
            <IconButton
              color="inherit"
              edge="start"
              onClick={() => setMobileOpen(true)}
              sx={{ mr: 2, display: { sm: "none" } }}
            >
              <MenuIcon />
            </IconButton>
            <Typography variant="subtitle2" color="text.secondary">
              Signed in as {user.email}
            </Typography>
          </Box>
          <Tooltip title="Notifications">
            <IconButton color="inherit" onClick={() => navigate("/notifications")}>
              <Badge badgeContent={unreadCount} color="error">
                <NotificationsIcon />
              </Badge>
            </IconButton>
          </Tooltip>
        </Toolbar>
      </AppBar>
      <Box component="nav" sx={{ width: { sm: drawerWidth }, flexShrink: { sm: 0 } }}>
        <Drawer
          variant="temporary"
          open={mobileOpen}
          onClose={() => setMobileOpen(false)}
          ModalProps={{ keepMounted: true }}
          sx={{ display: { xs: "block", sm: "none" }, "& .MuiDrawer-paper": { width: drawerWidth } }}
        >
          {drawer}
        </Drawer>
        <Drawer
          variant="permanent"
          sx={{ display: { xs: "none", sm: "block" }, "& .MuiDrawer-paper": { width: drawerWidth, boxSizing: "border-box" } }}
          open
        >
          {drawer}
        </Drawer>
      </Box>
      <Box component="main" sx={{ flexGrow: 1, p: 3, width: { sm: `calc(100% - ${drawerWidth}px)` } }}>
        <Toolbar />
        <Outlet />
      </Box>
    </Box>
  );
}
