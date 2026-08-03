import { Timestamp, collection, doc, serverTimestamp, writeBatch } from "firebase/firestore";
import { db } from "../firebase";

export interface NewMatchInput {
  name: string;
  date: Date;
  venue: string;
  turfId: string;
  overs: number;
  teamAName: string;
  teamAPlayerIds: string[];
  teamACaptainId: string;
  teamAViceCaptainId: string | null;
  teamAWicketKeeperId: string | null;
  teamBName: string;
  teamBPlayerIds: string[];
  teamBCaptainId: string;
  teamBViceCaptainId: string | null;
  teamBWicketKeeperId: string | null;
  createdBy: string;
}

/** Pre-generates the match/teamA/teamB doc IDs client-side and writes all
 * three in a single batch — mirrors mobile's
 * MatchRemoteDatasource.createMatch, including leaving `umpireId: null`
 * (assigned later at the toss step, which stays mobile-only). */
export async function createMatch(input: NewMatchInput): Promise<string> {
  const matchRef = doc(collection(db, "matches"));
  const teamARef = doc(collection(db, "teams"));
  const teamBRef = doc(collection(db, "teams"));

  const batch = writeBatch(db);
  batch.set(matchRef, {
    name: input.name,
    date: Timestamp.fromDate(input.date),
    venue: input.venue,
    turfId: input.turfId,
    overs: input.overs,
    teamAId: teamARef.id,
    teamBId: teamBRef.id,
    playerIds: [...new Set([...input.teamAPlayerIds, ...input.teamBPlayerIds])],
    umpireId: null,
    status: "scheduled",
    toss: null,
    battingFirstTeamId: null,
    currentInningsNo: null,
    liveStartedAt: null,
    result: null,
    turfHoursPlayed: null,
    turfCostTotal: null,
    createdAt: serverTimestamp(),
    createdBy: input.createdBy,
  });
  batch.set(teamARef, {
    matchId: matchRef.id,
    name: input.teamAName,
    side: "A",
    playerIds: input.teamAPlayerIds,
    captainId: input.teamACaptainId,
    viceCaptainId: input.teamAViceCaptainId,
    wicketKeeperId: input.teamAWicketKeeperId,
  });
  batch.set(teamBRef, {
    matchId: matchRef.id,
    name: input.teamBName,
    side: "B",
    playerIds: input.teamBPlayerIds,
    captainId: input.teamBCaptainId,
    viceCaptainId: input.teamBViceCaptainId,
    wicketKeeperId: input.teamBWicketKeeperId,
  });

  await batch.commit();
  return matchRef.id;
}
