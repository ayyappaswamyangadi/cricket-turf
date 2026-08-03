import type { Player } from "../types/firestore";

/** Name and a permanent username are mandatory before a player can start
 * a match — both default to "" from the onUserCreate auth trigger. */
export function isProfileComplete(player: Pick<Player, "name" | "nickname"> | null | undefined): boolean {
  return !!player && player.name.trim().length > 0 && player.nickname.trim().length > 0;
}
