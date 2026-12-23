import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/auth.dart';
import 'data/db.dart';
import 'providers.dart';
import 'ui/home_shell.dart';
import 'ui/scan/scan_feedback.dart';
import 'ui/login_page.dart';
import 'ui/sheet_picker_page.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = AuthService();
  // 로그인 초기화가 실패하거나 멈춰도 화면은 띄운다 (흰 화면 방지).
  // 실패하면 로그인 화면이 나오고, 원인은 로그로 확인한다.
  try {
    await auth.init().timeout(const Duration(seconds: 10));
  } catch (e, st) {
    debugPrint('[auth] init failed: $e\n$st');
  }
  final db = AppDatabase();
  // 첫 스캔 소리가 늦지 않게 효과음을 미리 불러 둔다 (기다리지 않음)
  ScanFeedback.instance.preload();

  runApp(ProviderScope(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      databaseProvider.overrideWithValue(db),
    ],
    child: const BarcodeApp(),
  ));
}

class BarcodeApp extends StatelessWidget {
  const BarcodeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '라벨 스캐너',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const _Root(),
      );
}

/// 로그인 여부와 시트 설정 여부에 따라 첫 화면을 고른다.
class _Root extends ConsumerStatefulWidget {
  const _Root();

  @override
  ConsumerState<_Root> createState() => _RootState();
}

class _RootState extends ConsumerState<_Root> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncOnOpen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncOnOpen();
  }

  /// 앱을 열거나 돌아올 때: 대기 중인 기록 보내기 + (10분 지났으면) 상품 목록 새로 읽기.
  /// 카메라 권한 창이 닫힐 때도 resumed 가 오므로 매번 전체를 읽지 않는다.
  Future<void> _syncOnOpen() async {
    if (ref.read(authServiceProvider).currentUser == null) return;
    final sync = ref.read(syncServiceProvider);
    await sync.tryFlush();
    try {
      await sync.refreshProductsIfStale();
    } catch (_) {
      // 오프라인이면 캐시로 계속 쓴다
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final settings = ref.watch(settingsProvider);

    ref.listen(currentUserProvider, (prev, next) {
      if (prev?.value == null && next.value != null) _syncOnOpen();
    });

    if (user.isLoading || settings.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (user.value == null) return const LoginPage();
    if (!(settings.value?.isSheetReady ?? false)) return const SheetPickerPage(firstRun: true);
    return const HomeShell();
  }
}
