import { useNavigate } from "react-router-dom";
import CreateMatchForm from "../../components/CreateMatchForm";
import { playerRoutes } from "../../routes";

export default function CreateMatchPage() {
  const navigate = useNavigate();
  return (
    <CreateMatchForm onCreated={(matchId) => navigate(playerRoutes.matchDetail(matchId), { replace: true })} />
  );
}
