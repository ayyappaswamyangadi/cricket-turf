import { useNavigate } from "react-router-dom";
import CreateMatchForm from "../components/CreateMatchForm";

/** Admin's `/admin/matches/new` — same form as the player app's
 * `/matches/new`, just landing back on the admin match log instead of the
 * player match-detail route on success. */
export default function MatchCreatePage() {
  const navigate = useNavigate();
  return <CreateMatchForm onCreated={(matchId) => navigate(`/admin/matches/${matchId}`, { replace: true })} />;
}
