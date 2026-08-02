import { useState } from "react";
import { Navigate, NavLink, Outlet } from "react-router-dom";
import {
  AppBar,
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
  Typography,
} from "@mui/material";
import MenuIcon from "@mui/icons-material/Menu";
import DashboardIcon from "@mui/icons-material/DashboardOutlined";
import SportsCricketIcon from "@mui/icons-material/SportsCricketOutlined";
import PeopleIcon from "@mui/icons-material/PeopleOutlined";
import StadiumIcon from "@mui/icons-material/StadiumOutlined";
import CasinoIcon from "@mui/icons-material/CasinoOutlined";
import DescriptionIcon from "@mui/icons-material/DescriptionOutlined";
import LogoutIcon from "@mui/icons-material/LogoutOutlined";
import { useAuth } from "../hooks/useAuth";

const drawerWidth = 220;

const navItems = [
  { to: "/admin", label: "Dashboard", icon: <DashboardIcon /> },
  { to: "/admin/matches", label: "Matches", icon: <SportsCricketIcon /> },
  { to: "/admin/players", label: "Players", icon: <PeopleIcon /> },
  { to: "/admin/turf", label: "Turf", icon: <StadiumIcon /> },
  { to: "/admin/bets", label: "Bets", icon: <CasinoIcon /> },
  { to: "/admin/reports", label: "Reports", icon: <DescriptionIcon /> },
];

/** Gates every nested route on `role === 'admin'` — the client-side half
 * of the authorization story; firestore.rules is the half that actually
 * matters if this check is ever bypassed. Non-admins are bounced to the
 * player app at `/`, not `/login` — they're valid signed-in users now,
 * just not admins (see App.tsx's role-routed structure). */
export default function AppLayout() {
  const { user, role, loading, signOut } = useAuth();
  const [mobileOpen, setMobileOpen] = useState(false);

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 10 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!user) {
    return <Navigate to="/login" replace />;
  }
  if (role !== "admin") {
    return <Navigate to="/" replace />;
  }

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
            end={item.to === "/admin"}
            sx={{
              "&.active": {
                bgcolor: "action.selected",
                fontWeight: 600,
              },
            }}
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
        <Toolbar>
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
      <Box
        component="main"
        sx={{ flexGrow: 1, p: 3, width: { sm: `calc(100% - ${drawerWidth}px)` } }}
      >
        <Toolbar />
        <Outlet />
      </Box>
    </Box>
  );
}
