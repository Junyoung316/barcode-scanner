import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'db.g.dart';

/// 시트에서 불러온 상품 (바코드 = 라벨 바코드 = 상품 바코드)
class Products extends Table {
  TextColumn get barcode => text()();
  TextColumn get name => text()();
  TextColumn get option => text().withDefault(const Constant(''))();
  TextColumn get imageUrl => text().nullable()();

  @override
  Set<Column> get primaryKey => {barcode};
}

/// 스캔 기록. synced=false 인 것이 시트 전송 대기열이다.
class ScanLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get at => dateTime()();

  /// LogKind.name (lookup / missing / ok / fail)
  TextColumn get kind => text()();
  TextColumn get barcode => text()();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get option => text().withDefault(const Constant(''))();

  /// 검수 기준 바코드 (검수 기록에만)
  TextColumn get expected => text().nullable()();
  TextColumn get worker => text().withDefault(const Constant(''))();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

/// 간단한 설정 저장소
class Prefs extends Table {
  TextColumn get prefKey => text()();
  TextColumn get prefValue => text()();

  @override
  Set<Column> get primaryKey => {prefKey};
}

enum LogKind {
  lookup('조회'),
  missing('시트에 없음'),
  ok('검수 일치'),
  fail('검수 불일치');

  const LogKind(this.label);
  final String label;

  static LogKind parse(String s) =>
      LogKind.values.firstWhere((k) => k.name == s, orElse: () => LogKind.lookup);
}

@DriftDatabase(tables: [Products, ScanLogs, Prefs])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'barcode_scanner'));

  @override
  int get schemaVersion => 1;

  // ---------- 상품 ----------

  Future<Product?> productByBarcode(String code) =>
      (select(products)..where((t) => t.barcode.equals(code))).getSingleOrNull();

  /// 이름은 같고 옵션이 다른 상품 (조회 화면의 "같은 상품")
  Future<List<Product>> siblings(Product p) => (select(products)
        ..where((t) => t.name.equals(p.name) & t.barcode.equals(p.barcode).not())
        ..orderBy([(t) => OrderingTerm.asc(t.option)])
        ..limit(5))
      .get();

  Stream<List<Product>> searchProducts(String query) {
    final q = query.trim();
    final stmt = select(products)
      ..orderBy([(t) => OrderingTerm.asc(t.name), (t) => OrderingTerm.asc(t.option)])
      ..limit(200);
    if (q.isNotEmpty) {
      final like = '%$q%';
      stmt.where((t) => t.name.like(like) | t.option.like(like) | t.barcode.like(like));
    }
    return stmt.watch();
  }

  Stream<int> watchProductCount() {
    final c = products.barcode.count();
    return (selectOnly(products)..addColumns([c])).map((r) => r.read(c) ?? 0).watchSingle();
  }

  /// 시트 내용으로 상품 캐시를 통째로 바꾼다.
  Future<void> upsertProduct(ProductsCompanion row) => into(products).insertOnConflictUpdate(row);

  Future<void> deleteProduct(String barcode) => (delete(products)..where((t) => t.barcode.equals(barcode))).go();

  /// 상품 등록 화면의 상품명 자동완성용
  Future<List<String>> productNames() async {
    final q = selectOnly(products, distinct: true)
      ..addColumns([products.name])
      ..orderBy([OrderingTerm.asc(products.name)]);
    return [for (final r in await q.get()) r.read(products.name) ?? ''];
  }

  Future<void> replaceProducts(List<ProductsCompanion> rows) => batch((b) {
        b.deleteAll(products);
        b.insertAll(products, rows, mode: InsertMode.insertOrReplace);
      });

  // ---------- 기록 ----------

  Future<int> addLog({
    required LogKind kind,
    required String barcode,
    String name = '',
    String option = '',
    String? expected,
    String worker = '',
  }) =>
      into(scanLogs).insert(ScanLogsCompanion.insert(
        at: DateTime.now(),
        kind: kind.name,
        barcode: barcode,
        name: Value(name),
        option: Value(option),
        expected: Value(expected),
        worker: Value(worker),
      ));

  Stream<List<ScanLog>> watchLogs({int limit = 300}) => (select(scanLogs)
        ..orderBy([(t) => OrderingTerm.desc(t.at)])
        ..limit(limit))
      .watch();

  Future<List<ScanLog>> pendingLogs() => (select(scanLogs)
        ..where((t) => t.synced.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.at)]))
      .get();

  Stream<int> watchPendingCount() {
    final c = scanLogs.id.count();
    return (selectOnly(scanLogs)
          ..addColumns([c])
          ..where(scanLogs.synced.equals(false)))
        .map((r) => r.read(c) ?? 0)
        .watchSingle();
  }

  Future<void> markSynced(List<int> ids) =>
      (update(scanLogs)..where((t) => t.id.isIn(ids))).write(const ScanLogsCompanion(synced: Value(true)));

  /// 시트로 보낸 지 오래된 기록을 휴대폰에서 지운다.
  Future<int> pruneSyncedLogs(Duration keep) => (delete(scanLogs)
        ..where((t) => t.synced.equals(true) & t.at.isSmallerThanValue(DateTime.now().subtract(keep))))
      .go();

  Future<void> deletePendingLogs() => (delete(scanLogs)..where((t) => t.synced.equals(false))).go();

  // ---------- 설정 ----------

  Future<String?> getPref(String key) async =>
      (await (select(prefs)..where((t) => t.prefKey.equals(key))).getSingleOrNull())?.prefValue;

  Stream<Map<String, String>> watchPrefs() =>
      select(prefs).watch().map((rows) => {for (final r in rows) r.prefKey: r.prefValue});

  Future<void> setPref(String key, String? value) async {
    if (value == null) {
      await (delete(prefs)..where((t) => t.prefKey.equals(key))).go();
    } else {
      await into(prefs).insertOnConflictUpdate(PrefsCompanion.insert(prefKey: key, prefValue: value));
    }
  }

  Future<void> setPrefs(Map<String, String?> values) => transaction(() async {
        for (final e in values.entries) {
          await setPref(e.key, e.value);
        }
      });
}
