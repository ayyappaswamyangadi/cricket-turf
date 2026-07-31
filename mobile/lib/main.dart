import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

// TODO(M2): initialize Firebase here once `flutterfire configure` has
// generated firebase_options.dart:
//   WidgetsFlutterBinding.ensureInitialized();
//   await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
//   FirebaseFirestore.instance.settings =
//       const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
void main() {
  runApp(const ProviderScope(child: CricketTurfApp()));
}
