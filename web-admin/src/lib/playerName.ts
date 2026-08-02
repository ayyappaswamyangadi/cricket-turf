import type { Player } from "../types/firestore";

// Mirrors mobile's Player.displayName getter.
export function displayName(player: Pick<Player, "name" | "nickname"> | undefined): string {
  if (!player) return "";
  return player.nickname ? player.nickname : player.name;
}

export function nameLookup(players: Player[]): (id: string | null | undefined) => string {
  const byId = new Map(players.map((p) => [p.id, p]));
  return (id) => (id ? displayName(byId.get(id)) || id : "");
}
