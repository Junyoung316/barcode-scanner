import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'data/auth.dart';
import 'data/db.dart';
import 'data/drive_repo.dart';
import 'data/settings.dart';
import 'data/sheets_repo.dart';
import 'data/sync.dart';

/// main() 에서 초기화한 인스턴스로 덮어쓴다 (ProviderScope overrides).
final authServiceProvider = Provider<AuthService>((ref) => throw UnimplementedError());
final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());

final sheetsRepoProvider = Provider<SheetsRepository>((ref) => SheetsRepository(ref.watch(authServiceProvider)));

final driveRepoProvider = Provider<DriveRepository>((ref) => DriveRepository(ref.watch(authServiceProvider)));

final syncServiceProvider =
    Provider<SyncService>((ref) => SyncService(ref.watch(databaseProvider), ref.watch(sheetsRepoProvider)));

final currentUserProvider = StreamProvider<GoogleSignInAccount?>((ref) async* {
  final auth = ref.watch(authServiceProvider);
  yield auth.currentUser;
  yield* auth.userChanges;
});

final settingsProvider = StreamProvider<AppSettings>(
  (ref) => ref.watch(databaseProvider).watchPrefs().map(AppSettings.new),
);

final productCountProvider = StreamProvider<int>((ref) => ref.watch(databaseProvider).watchProductCount());

final pendingCountProvider = StreamProvider<int>((ref) => ref.watch(databaseProvider).watchPendingCount());

final logsProvider = StreamProvider<List<ScanLog>>((ref) => ref.watch(databaseProvider).watchLogs());
