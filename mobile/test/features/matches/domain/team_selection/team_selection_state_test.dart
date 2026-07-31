import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/matches/domain/team_selection/team_selection_state.dart';

void main() {
  group('TeamSelectionState', () {
    test('toggling a player onto team A assigns them', () {
      const state = TeamSelectionState();
      final next = state.toggle('p1', 'A');
      expect(next.assignedSide('p1'), 'A');
    });

    test('toggling the same player+side again unassigns (checkbox semantics)', () {
      final state = const TeamSelectionState().toggle('p1', 'A');
      final next = state.toggle('p1', 'A');
      expect(next.assignedSide('p1'), isNull);
    });

    test('a player can never be on both teams — moving to B removes from A', () {
      final state = const TeamSelectionState().toggle('p1', 'A');
      final next = state.toggle('p1', 'B');
      expect(next.assignedSide('p1'), 'B');
      expect(next.teamAPlayerIds.contains('p1'), isFalse);
    });

    test('removing a player from a team clears any role they held', () {
      var state = const TeamSelectionState().toggle('p1', 'A');
      state = state.setCaptain('A', 'p1');
      expect(state.teamACaptainId, 'p1');

      final next = state.toggle('p1', 'B'); // moves p1 off team A
      expect(next.teamACaptainId, isNull);
    });

    test('cannot assign a captain who is not a member of that team', () {
      final state = const TeamSelectionState().toggle('p1', 'A');
      final next = state.setCaptain('A', 'someone-not-on-team-a');
      expect(next.teamACaptainId, isNull); // rejected, unchanged
    });

    test('isValid requires both teams non-empty with all three roles set', () {
      var state = const TeamSelectionState();
      expect(state.isValid, isFalse);

      state = state.toggle('a1', 'A').toggle('a2', 'A').toggle('a3', 'A');
      state = state.toggle('b1', 'B').toggle('b2', 'B').toggle('b3', 'B');
      expect(state.isValid, isFalse); // no roles set yet

      state = state
          .setCaptain('A', 'a1')
          .setViceCaptain('A', 'a2')
          .setWicketKeeper('A', 'a3')
          .setCaptain('B', 'b1')
          .setViceCaptain('B', 'b2')
          .setWicketKeeper('B', 'b3');
      expect(state.isValid, isTrue);
    });

    test('clearing a role by passing null unsets it', () {
      var state = const TeamSelectionState().toggle('p1', 'A');
      state = state.setCaptain('A', 'p1');
      state = state.setCaptain('A', null);
      expect(state.teamACaptainId, isNull);
    });
  });
}
