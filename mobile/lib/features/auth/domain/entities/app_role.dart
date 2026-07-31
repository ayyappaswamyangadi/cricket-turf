/// Mirrors the Firebase Auth custom claim `role` set by the `setUserRole`
/// Cloud Function callable (see firebase/functions/src/callable/setUserRole.ts)
/// and the `onUserCreate` trigger's default. This is the ONLY source of
/// truth for authorization on the client — never `players/{uid}.role`,
/// which is a denormalized display-only copy (see
/// shared/firestore-schema.md's "Authorization model summary").
enum AppRole {
  admin,
  umpire,
  player;

  static AppRole fromClaim(Object? value) {
    return AppRole.values.firstWhere(
      (r) => r.name == value,
      orElse: () => AppRole.player,
    );
  }
}
