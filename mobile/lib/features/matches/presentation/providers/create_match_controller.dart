import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/new_match_input.dart';
import 'match_providers.dart';

class CreateMatchController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  /// Returns the new match's ID on success, or null on failure (the error
  /// is available via `state.error` for the screen to display).
  Future<String?> submit(NewMatchInput input) async {
    state = const AsyncLoading();
    final result = await ref.read(matchRepositoryProvider).createMatch(input);
    return result.when(
      ok: (id) {
        state = const AsyncData(null);
        return id;
      },
      err: (failure) {
        state = AsyncError(failure, StackTrace.current);
        return null;
      },
    );
  }
}

final createMatchControllerProvider =
    AsyncNotifierProvider<CreateMatchController, void>(
      CreateMatchController.new,
    );
