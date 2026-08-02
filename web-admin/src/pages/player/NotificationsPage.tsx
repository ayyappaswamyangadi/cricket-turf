import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { List, ListItemButton, ListItemIcon, ListItemText, Typography } from "@mui/material";
import EventAvailableOutlinedIcon from "@mui/icons-material/EventAvailableOutlined";
import SportsCricketOutlinedIcon from "@mui/icons-material/SportsCricketOutlined";
import ScoreboardOutlinedIcon from "@mui/icons-material/ScoreboardOutlined";
import EmojiEventsOutlinedIcon from "@mui/icons-material/EmojiEventsOutlined";
import AccountBalanceWalletOutlinedIcon from "@mui/icons-material/AccountBalanceWalletOutlined";
import CasinoOutlinedIcon from "@mui/icons-material/CasinoOutlined";
import NotificationsNoneIcon from "@mui/icons-material/NotificationsNone";
import { useNotifications, useUnreadNotificationCount } from "../../hooks/useNotifications";
import { playerRoutes } from "../../routes";

const icons: Record<string, typeof EventAvailableOutlinedIcon> = {
  match_created: EventAvailableOutlinedIcon,
  match_starting: SportsCricketOutlinedIcon,
  live_score_update: ScoreboardOutlinedIcon,
  match_finished: EmojiEventsOutlinedIcon,
  turf_payment_pending: AccountBalanceWalletOutlinedIcon,
  bet_settlement_pending: CasinoOutlinedIcon,
};

/** Notification inbox — mirrors mobile's notifications_screen.dart,
 * marking the per-device "last seen" watermark as read on mount. */
export default function NotificationsPage() {
  const navigate = useNavigate();
  const { data: notifications, loading } = useNotifications();
  const { markSeenNow } = useUnreadNotificationCount();

  useEffect(() => {
    markSeenNow();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  if (!loading && notifications.length === 0) {
    return (
      <Typography variant="body2" color="text.secondary">
        No notifications yet.
      </Typography>
    );
  }

  return (
    <List>
      {notifications.map((n) => {
        const Icon = icons[n.type] ?? NotificationsNoneIcon;
        return (
          <ListItemButton
            key={n.id}
            divider
            disabled={!n.matchId}
            onClick={() => n.matchId && navigate(playerRoutes.matchDetail(n.matchId))}
          >
            <ListItemIcon>
              <Icon />
            </ListItemIcon>
            <ListItemText
              primary={n.title}
              secondary={n.body}
            />
            <Typography variant="caption" color="text.secondary" sx={{ whiteSpace: "nowrap", ml: 2 }}>
              {n.createdAt.toDate().toLocaleString(undefined, { month: "short", day: "numeric", hour: "numeric", minute: "2-digit" })}
            </Typography>
          </ListItemButton>
        );
      })}
    </List>
  );
}
