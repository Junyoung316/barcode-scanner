import 'package:drift/drift.dart' show Value;

import '../config.dart';
import 'db.dart';
import 'settings.dart';
import 'sheets_repo.dart';

/// 시트 ↔ 로컬 DB 동기화
class SyncService {
  SyncService(this._db, this._repo);
  final AppDatabase _db;
  final SheetsRepository _repo;
  bool _flushing = false;

  Future<AppSettings> _settings() async => AppSettings(await _db.watchPrefs().first);

  /// 상품 탭을 다시 읽어 캐시를 바꾼다. 불러온 상품 수를 돌려준다.
  Future<int> refreshProducts() async {
    final s = await _settings();
    if (!s.isSheetReady) return 0;
    final rows = await _repo.fetchProducts(s);
    await _db.replaceProducts(rows);
    await _db.setPref(PrefKeys.lastSync, DateTime.now().toIso8601String());
    return rows.length;
  }

  /// 전송 대기 중인 기록을 시트로 보낸다. 보낸 개수를 돌려준다.
  /// 실패하면 예외를 던지고 기록은 대기열에 그대로 남는다.
  Future<int> flushLogs() async {
    if (_flushing) return 0;
    _flushing = true;
    try {
      final s = await _settings();
      if (!s.isSheetReady || s.logTab == null) return 0;
      final pending = await _db.pendingLogs();
      if (pending.isEmpty) return 0;
      await _repo.appendLogs(s, pending);
      await _db.markSynced([for (final l in pending) l.id]);
      await _db.pruneSyncedLogs(AppConfig.keepSyncedLogs);
      return pending.length;
    } finally {
      _flushing = false;
    }
  }

  /// 시트에 상품을 추가하고, 성공하면 휴대폰 DB 에도 바로 넣는다.
  Future<Product> registerProduct({
    required String barcode,
    required String name,
    String option = '',
    String? imageUrl,
  }) async {
    final s = await _settings();
    if (!s.isSheetReady) throw StateError('시트가 연결되어 있지 않아요.');
    final existing = await _db.productByBarcode(barcode);
    if (existing != null) return existing;
    await _repo.appendProduct(s, barcode: barcode, name: name, option: option, imageUrl: imageUrl);
    await _db.upsertProduct(ProductsCompanion.insert(
      barcode: barcode,
      name: name,
      option: Value(option),
      imageUrl: Value(imageUrl),
    ));
    return (await _db.productByBarcode(barcode))!;
  }

  /// 이미 있는 상품의 이미지를 바꾼다 (시트의 이미지 칸 + 휴대폰 DB). [imageUrl] 이 빈 문자열이면 지운다.
  Future<Product> setProductImage(Product p, String imageUrl) async {
    final s = await _settings();
    if (!s.isSheetReady) throw StateError('시트가 연결되어 있지 않아요.');
    await _repo.updateProductImage(s, barcode: p.barcode, imageUrl: imageUrl);
    await _db.upsertProduct(p.toCompanion(true).copyWith(imageUrl: Value(imageUrl.isEmpty ? null : imageUrl)));
    return (await _db.productByBarcode(p.barcode))!;
  }

  /// 이미 있는 상품의 상품명 · 옵션 · 이미지를 바꾼다 (시트 + 휴대폰 DB).
  /// 라벨 출력용 상품명 열이 연결돼 있으면 "상품 / 옵션" 으로 같이 바꾼다.
  Future<Product> updateProduct(Product p, {required String name, required String option, String? imageUrl}) async {
    final s = await _settings();
    if (!s.isSheetReady) throw StateError('시트가 연결되어 있지 않아요.');
    final hasImageColumn = s.column('image').isNotEmpty;
    final image = imageUrl ?? '';
    await _repo.updateProduct(
      s,
      barcode: p.barcode,
      name: name,
      option: option,
      // 이미지 열이 없으면 이미지는 건드리지 않는다
      imageUrl: hasImageColumn ? image : null,
    );
    await _db.upsertProduct(p.toCompanion(true).copyWith(
      name: Value(name),
      option: Value(option),
      imageUrl: hasImageColumn ? Value(image.isEmpty ? null : image) : const Value.absent(),
    ));
    return (await _db.productByBarcode(p.barcode))!;
  }

  /// 시트 상품 탭에서 이 상품의 행을 지우고 휴대폰 DB 에서도 지운다.
  /// (드라이브에 올린 사진과 스캔 기록은 그대로 둔다)
  Future<void> deleteProduct(Product p) async {
    final s = await _settings();
    if (!s.isSheetReady) throw StateError('시트가 연결되어 있지 않아요.');
    await _repo.deleteProduct(s, barcode: p.barcode);
    await _db.deleteProduct(p.barcode);
  }

  /// 마지막으로 불러온 지 [AppConfig.productRefreshInterval] 이상 지났을 때만 다시 읽는다.
  Future<void> refreshProductsIfStale() async {
    final last = (await _settings()).lastSync;
    if (last != null && DateTime.now().difference(last) < AppConfig.productRefreshInterval) return;
    await refreshProducts();
  }

  /// 조용히 보내기 (실패해도 대기열에 남으니 무시)
  Future<void> tryFlush() async {
    try {
      await flushLogs();
    } catch (_) {}
  }
}
