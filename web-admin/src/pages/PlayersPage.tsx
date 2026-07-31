import { useState } from "react";
import {
  Avatar,
  Box,
  Chip,
  MenuItem,
  Select,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow,
  Typography,
  type SelectChangeEvent,
} from "@mui/material";
import { doc, updateDoc } from "firebase/firestore";
import { db } from "../firebase";
import { usePlayers } from "../hooks/usePlayers";
import { useSetUserRole } from "../hooks/useSetUserRole";
import type { AppRole } from "../types/firestore";

export default function PlayersPage() {
  const { data: players, loading } = usePlayers();
  const setUserRole = useSetUserRole();
  const [busyId, setBusyId] = useState<string | null>(null);

  const handleRoleChange = async (playerId: string, event: SelectChangeEvent) => {
    setBusyId(playerId);
    try {
      await setUserRole(playerId, event.target.value as AppRole);
    } finally {
      setBusyId(null);
    }
  };

  const toggleActive = async (playerId: string, isActive: boolean) => {
    setBusyId(playerId);
    try {
      await updateDoc(doc(db, "players", playerId), { isActive: !isActive });
    } finally {
      setBusyId(null);
    }
  };

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Players
      </Typography>
      <Table size="small">
        <TableHead>
          <TableRow>
            <TableCell>Player</TableCell>
            <TableCell>Mobile</TableCell>
            <TableCell>Matches</TableCell>
            <TableCell>Runs</TableCell>
            <TableCell>Wickets</TableCell>
            <TableCell>Turf pending</TableCell>
            <TableCell>Role</TableCell>
            <TableCell>Status</TableCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {!loading &&
            players.map((p) => (
              <TableRow key={p.id} hover>
                <TableCell>
                  <Box sx={{ display: "flex", alignItems: "center", gap: 1 }}>
                    <Avatar src={p.photoUrl ?? undefined} sx={{ width: 28, height: 28 }}>
                      {p.name.charAt(0)}
                    </Avatar>
                    {p.nickname || p.name}
                  </Box>
                </TableCell>
                <TableCell>{p.mobileNumber || "—"}</TableCell>
                <TableCell>{p.stats?.totalMatches ?? 0}</TableCell>
                <TableCell>{p.stats?.runs ?? 0}</TableCell>
                <TableCell>{p.stats?.wickets ?? 0}</TableCell>
                <TableCell>₹{p.turf?.pendingAmount ?? 0}</TableCell>
                <TableCell>
                  <Select
                    size="small"
                    value={p.role}
                    disabled={busyId === p.id}
                    onChange={(e) => handleRoleChange(p.id, e)}
                  >
                    <MenuItem value="player">player</MenuItem>
                    <MenuItem value="umpire">umpire</MenuItem>
                    <MenuItem value="admin">admin</MenuItem>
                  </Select>
                </TableCell>
                <TableCell>
                  <Chip
                    label={p.isActive ? "Active" : "Inactive"}
                    color={p.isActive ? "success" : "default"}
                    size="small"
                    onClick={() => toggleActive(p.id, p.isActive)}
                    disabled={busyId === p.id}
                  />
                </TableCell>
              </TableRow>
            ))}
        </TableBody>
      </Table>
    </Box>
  );
}
