import '../entities/team.dart';

abstract class TeamRepository {
  Stream<Team?> watchTeam(String teamId);
}
