import '../../domain/entities/team.dart';
import '../../domain/repositories/team_repository.dart';
import '../datasources/team_remote_datasource.dart';

class TeamRepositoryImpl implements TeamRepository {
  TeamRepositoryImpl(this._datasource);

  final TeamRemoteDatasource _datasource;

  @override
  Stream<Team?> watchTeam(String teamId) => _datasource.watchTeam(teamId);
}
