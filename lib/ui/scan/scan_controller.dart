import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config.dart';
import '../../data/db.dart';
import '../../data/settings.dart';
import '../../providers.dart';
import 'scan_feedback.dart';

enum ScanMode { lookup, verify }

class LookupResult {
  const LookupResult({required this.code, required this.product, required this.siblings, required this.at});
  final String code;
  final Product? product;
  final List<Product> siblings;
  final DateTime at;
}

class ScanState {
  const ScanState({
    this.mode = ScanMode.lookup,
    this.lookup,
    this.baseline,
    this.lastOkCode,
    this.failCode,
    this.failProduct,
    this.okCount = 0,
    this.failCount = 0,
    this.rejectedBaselineCode,
    this.pendingBaseline,
    this.pendingByScan = false,
  });

  final ScanMode mode;
  final LookupResult? lookup;

  /// 검수 기준 상품 (목록에서 고른 것)
  final Product? baseline;

  /// 가장 최근에 일치한 바코드 (검수 화면 2단계 표시용)
  final String? lastOkCode;

  /// 불일치가 나서 멈춘 상태면 그 바코드
  final String? failCode;
  final Product? failProduct;
  final int okCount;
  final int failCount;

  /// 검수 기준을 스캔으로 고르다가 시트 상품 목록에 없는 바코드가 들어오면 그 바코드.
  /// 화면이 알림을 띄우고, 닫으면 [ScanController.dismissRejectedBaseline] 로 비운다.
  final String? rejectedBaselineCode;

  /// 검수 기준 고르기 화면에서 골라 둔 상품 ("검수 시작"을 누르기 전)
  final Product? pendingBaseline;

  /// pendingBaseline 을 목록에서 누른 게 아니라 스캔으로 골랐는지 (목록을 그 상품으로 좁혀 보여 준다)
  final bool pendingByScan;

  bool get isFailed => failCode != null;

  ScanState copyWith({
    ScanMode? mode,
    LookupResult? lookup,
    Product? baseline,
    bool clearBaseline = false,
    String? lastOkCode,
    bool clearLastOk = false,
    String? failCode,
    Product? failProduct,
    bool clearFail = false,
    int? okCount,
    int? failCount,
    String? rejectedBaselineCode,
    bool clearRejectedBaseline = false,
    Product? pendingBaseline,
    bool? pendingByScan,
    bool clearPending = false,
  }) =>
      ScanState(
        mode: mode ?? this.mode,
        lookup: lookup ?? this.lookup,
        baseline: clearBaseline ? null : (baseline ?? this.baseline),
        lastOkCode: clearLastOk ? null : (lastOkCode ?? this.lastOkCode),
        failCode: clearFail ? null : (failCode ?? this.failCode),
        failProduct: clearFail ? null : (failProduct ?? this.failProduct),
        okCount: okCount ?? this.okCount,
        failCount: failCount ?? this.failCount,
        rejectedBaselineCode:
            clearRejectedBaseline ? null : (rejectedBaselineCode ?? this.rejectedBaselineCode),
        pendingBaseline: clearPending ? null : (pendingBaseline ?? this.pendingBaseline),
        pendingByScan: clearPending ? false : (pendingByScan ?? this.pendingByScan),
      );
}

final scanControllerProvider = NotifierProvider<ScanController, ScanState>(ScanController.new);

class ScanController extends Notifier<ScanState> {
  String? _lastCode;
  DateTime _lastSeen = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  ScanState build() => const ScanState();

  AppDatabase get _db => ref.read(databaseProvider);
  String get _worker => ref.read(authServiceProvider).currentUser?.email ?? '';

  void setMode(ScanMode mode) => state = state.copyWith(mode: mode);

  void chooseBaseline(Product p) => state = ScanState(mode: ScanMode.verify, baseline: p, lookup: state.lookup);

  void clearBaseline() =>
      state = state.copyWith(clearBaseline: true, clearLastOk: true, clearFail: true, clearPending: true);

  /// 검수 기준 고르기 목록에서 상품을 눌렀을 때 (검수는 "검수 시작"을 눌러야 시작)
  void pickPending(Product p) => state = state.copyWith(pendingBaseline: p, pendingByScan: false);

  /// 카메라·블루투스 스캐너·직접 입력이 모두 여기로 들어온다.
  ///
  /// manual=true (블루투스 스캐너, 직접 입력): 사람이 의도한 스캔이라 매번 처리한다.
  /// manual=false (카메라): 같은 바코드가 계속 보이는 동안은 한 번만 처리하고,
  /// rescanGap 이상 안 보였다가 다시 보이면 새 상품으로 처리한다.
  Future<void> handleCode(String raw, {bool manual = false}) async {
    final code = normalizeBarcode(raw);
    if (code.isEmpty) return;
    final now = DateTime.now();
    final stillInView = code == _lastCode && now.difference(_lastSeen) < AppConfig.rescanGap;
    _lastCode = code;
    _lastSeen = now;
    if (!manual && stillInView) return;

    switch (state.mode) {
      case ScanMode.lookup:
        await _lookup(code);
      case ScanMode.verify:
        if (state.baseline == null) {
          await _pickBaseline(code);
        } else {
          await _verify(code);
        }
    }
  }

  /// 상품 등록 직후: 방금 등록한 상품을 조회 결과로 보여준다.
  Future<void> showRegistered(Product p) async {
    final siblings = await _db.siblings(p);
    state = state.copyWith(lookup: LookupResult(code: p.barcode, product: p, siblings: siblings, at: DateTime.now()));
  }

  /// 상품을 지운 뒤: 조회 결과를 "시트에 없음" 으로 바꾸고, 검수 기준이었다면 비운다.
  void showDeleted(String code) {
    final wasBaseline = state.baseline?.barcode == code;
    final wasPending = state.pendingBaseline?.barcode == code;
    state = state.copyWith(
      lookup: LookupResult(code: code, product: null, siblings: const [], at: DateTime.now()),
      clearBaseline: wasBaseline,
      clearLastOk: wasBaseline,
      clearFail: wasBaseline,
      clearPending: wasPending,
    );
  }

  Future<void> _lookup(String code) async {
    final p = await _db.productByBarcode(code);
    final siblings = p == null ? const <Product>[] : await _db.siblings(p);
    state = state.copyWith(lookup: LookupResult(code: code, product: p, siblings: siblings, at: DateTime.now()));
    await _feedback(ok: p != null);
    await _db.addLog(
      kind: p == null ? LogKind.missing : LogKind.lookup,
      barcode: code,
      name: p?.name ?? '',
      option: p?.option ?? '',
      worker: _worker,
    );
    _flushLater();
  }

  /// 검수 기준 고르기 화면에서 스캔: 시트 상품 목록에 있으면 그 상품을 골라 두고("검수 시작"을 눌러야 시작),
  /// 없으면 알림을 띄우도록 rejectedBaselineCode 를 채운다.
  Future<void> _pickBaseline(String code) async {
    // 알림이 떠 있는 동안 들어오는 스캔은 무시한다
    if (state.rejectedBaselineCode != null) return;
    final p = await _db.productByBarcode(code);
    if (state.mode != ScanMode.verify || state.baseline != null) return; // 기다리는 사이 화면이 바뀜
    if (p == null) {
      state = state.copyWith(rejectedBaselineCode: code);
      await _feedback(ok: false);
      return;
    }
    state = state.copyWith(pendingBaseline: p, pendingByScan: true);
    await _feedback(ok: true);
    // "검수 시작"을 누를 때 기준 라벨이 카메라에 계속 보이고 있으면 첫 검수로 세지 않는다
    // (handleCode 가 이 바코드를 볼 때마다 _lastSeen 을 갱신하므로 화면에서 치울 때까지 무시된다)
  }

  /// 사용할 수 없는 기준 바코드 알림을 닫았을 때
  void dismissRejectedBaseline() {
    final code = state.rejectedBaselineCode;
    if (code == null) return;
    // 같은 라벨이 화면에 남아 있어도 바로 다시 알림이 뜨지 않게 한다
    _lastCode = code;
    _lastSeen = DateTime.now();
    state = state.copyWith(clearRejectedBaseline: true);
  }

  Future<void> _verify(String code) async {
    final base = state.baseline;
    if (base == null || state.isFailed) return;
    if (code == base.barcode) {
      state = state.copyWith(lastOkCode: code, okCount: state.okCount + 1);
      await _feedback(ok: true);
      await _db.addLog(
        kind: LogKind.ok,
        barcode: code,
        name: base.name,
        option: base.option,
        expected: base.barcode,
        worker: _worker,
      );
      _flushLater();
    } else {
      final other = await _db.productByBarcode(code);
      state = state.copyWith(failCode: code, failProduct: other, failCount: state.failCount + 1);
      await _feedback(ok: false);
    }
  }

  /// 불일치 화면의 버튼. record=true 면 불일치 기록을 남기고 넘어간다.
  Future<void> resolveFail({required bool record}) async {
    final code = state.failCode;
    final base = state.baseline;
    if (code == null || base == null) return;
    if (record) {
      await _db.addLog(
        kind: LogKind.fail,
        barcode: code,
        name: state.failProduct?.name ?? '',
        option: state.failProduct?.option ?? '',
        expected: base.barcode,
        worker: _worker,
      );
      _flushLater();
    }
    // 화면에 남아 있는 잘못된 라벨이 바로 다시 인식되지 않게 한다
    _lastCode = code;
    _lastSeen = DateTime.now();
    state = state.copyWith(clearFail: true, clearLastOk: true);
  }

  Future<void> _feedback({required bool ok}) async {
    final s = ref.read(settingsProvider).value;
    await ScanFeedback.instance.play(ok: ok, sound: s?.sound ?? true, vibrate: s?.vibrate ?? true);
  }

  void _flushLater() => ref.read(syncServiceProvider).tryFlush();
}
