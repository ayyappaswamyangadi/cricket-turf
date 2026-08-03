import { List, ListItem, ListItemText, Typography } from "@mui/material";
import { useMyBets } from "../../hooks/useMyBets";
import { useAuth } from "../../hooks/useAuth";
import { formatTimestampWithHint } from "../../lib/dateFormat";

/** Every bet the signed-in player has taken part in, with settlement
 * status once the match ends — mirrors mobile's betting_history_screen.dart. */
export default function BettingPage() {
  const { data: bets, loading } = useMyBets();
  const { user } = useAuth();
  const myUid = user?.uid;

  if (!loading && bets.length === 0) {
    return (
      <Typography variant="body2" color="text.secondary">
        No bets yet.
      </Typography>
    );
  }

  return (
    <List>
      {bets.map((bet) => {
        const myPick =
          bet.participants.find((p) => p.playerId === myUid)?.teamPicked ?? bet.participants[0]?.teamPicked;
        const myStatus = bet.settlement?.perPlayerStatus.find((s) => s.playerId === myUid);

        return (
          <ListItem key={bet.id} divider>
            <ListItemText
              primary={`₹${bet.amountPerPlayer} — picked Team ${myPick}`}
              secondary={formatTimestampWithHint(bet.createdAt)}
            />
            <Typography variant="body2">
              {myStatus
                ? `${myStatus.direction === "receive" ? "+" : "-"}₹${myStatus.amount} (${myStatus.status})`
                : bet.status === "settled"
                  ? "Settled"
                  : "Open"}
            </Typography>
          </ListItem>
        );
      })}
    </List>
  );
}
