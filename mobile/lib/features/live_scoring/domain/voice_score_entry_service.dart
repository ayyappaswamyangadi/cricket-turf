import 'scoring_engine/models/ball_event.dart';

/// Future-ready hook for voice-driven scoring ("umpire says 'four', ball
/// gets recorded") — explicitly listed as a bonus/future feature in the
/// product spec, not implemented yet. The interface exists now so
/// [LiveScoringController] (or the outcome-button-grid screen) has an
/// obvious seam to wire a real speech-recognition implementation into
/// later, without needing to touch the scoring engine or Firestore
/// layers at all — voice input is just another source of [BallEvent]s,
/// same as a button tap.
abstract class VoiceScoreEntryService {
  /// Starts listening; [onOutcomeRecognized] fires once per recognized
  /// delivery outcome, exactly like an outcome-button tap would.
  Future<void> startListening(void Function(BallEvent event) onOutcomeRecognized);

  Future<void> stopListening();

  bool get isListening;
}

/// No-op placeholder — always reports "not listening" and never invokes
/// the callback. Swap for a real implementation (e.g. wrapping
/// `speech_to_text` + a phrase-to-[BallEvent] grammar) when this feature
/// is actually built.
class NoopVoiceScoreEntryService implements VoiceScoreEntryService {
  @override
  bool get isListening => false;

  @override
  Future<void> startListening(
    void Function(BallEvent event) onOutcomeRecognized,
  ) async {}

  @override
  Future<void> stopListening() async {}
}
