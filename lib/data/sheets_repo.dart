import 'package:drift/drift.dart' show Value;
import 'package:googleapis/sheets/v4.dart';

import '../config.dart';
import 'auth.dart';
import 'db.dart';
import 'settings.dart';

/// 시트 이름을 A1 표기법에 안전하게 넣는다: '탭 이름'!A:G
String quoteTab(String tab) => "'${tab.replaceAll("'", "''")}'";

/// 화면에 그대로 보여줄 수 있는 시트 오류 (권한 없음, 없는 시트 등)
class SheetError implements Exception {
  const SheetError(this.message);
  final String message;
  @override
  String toString() => message;
}

class SheetInfo {
  const SheetInfo({required this.id, required this.title, required this.tabs});
  final String id;
  final String title;
  final List<String> tabs;
}

/// Google Sheets API 호출. 401 을 받으면 토큰을 비우고 한 번 다시 시도한다.
class SheetsRepository {
  SheetsRepository(this._auth);
  final AuthService _auth;

  Future<T> _call<T>(Future<T> Function(SheetsApi api) fn) async {
    for (var attempt = 0;; attempt++) {
      final auth = await _auth.authClient();
      try {
        return await fn(SheetsApi(auth.client));
      } on DetailedApiRequestError catch (e) {
        // 401 = 토큰 만료/무효 → 토큰을 비우고 한 번만 다시 시도, 그래도 안 되면 권한 재요청
        if (e.status == 401) {
          if (attempt == 0) {
            await _auth.invalidateToken(auth.accessToken);
            continue;
          }
          throw const NeedsAuthorization();
        }
        throw _toSheetError(e);
      } finally {
        auth.client.close();
      }
    }
  }

  Future<SheetInfo> sheetInfo(String spreadsheetId) => _call((api) async {
        final s = await api.spreadsheets.get(
          spreadsheetId,
          $fields: 'properties.title,sheets.properties.title',
        );
        return SheetInfo(
          id: spreadsheetId,
          title: s.properties?.title ?? '',
          tabs: [
            for (final sh in s.sheets ?? const <Sheet>[])
              if (sh.properties?.title != null) sh.properties!.title!,
          ],
        );
      });

  /// 탭의 첫 줄(열 이름)
  Future<List<String>> headers(String spreadsheetId, String tab) => _call((api) async {
        final r = await api.spreadsheets.values.get(spreadsheetId, '${quoteTab(tab)}!1:1');
        final row = (r.values?.isNotEmpty ?? false) ? r.values!.first : const <Object?>[];
        return [for (final c in row) '${c ?? ''}'.trim()];
      });

  /// 상품 탭 전체를 읽어 Products 행으로 바꾼다.
  Future<List<ProductsCompanion>> fetchProducts(AppSettings s) => _call((api) async {
        final r = await api.spreadsheets.values.get(s.sheetId!, quoteTab(s.productTab!));
        final rows = r.values ?? const <List<Object?>>[];
        if (rows.isEmpty) return const <ProductsCompanion>[];

        final header = [for (final c in rows.first) '${c ?? ''}'.trim()];
        int col(String field) => _columnIndex(header, s.column(field));
        final iName = col('name'), iOpt = col('option'), iCode = col('barcode'), iImg = col('image');
        if (iCode < 0 || iName < 0) {
          throw FormatException('상품 탭에서 "${s.column('barcode')}" 또는 "${s.column('name')}" 열을 찾지 못했어요.');
        }

        String cell(List<Object?> row, int i) => (i >= 0 && i < row.length) ? '${row[i] ?? ''}'.trim() : '';

        final byCode = <String, ProductsCompanion>{};
        for (final row in rows.skip(1)) {
          final code = cell(row, iCode);
          if (code.isEmpty) continue;
          final img = cell(row, iImg);
          byCode[code] = ProductsCompanion.insert(
            barcode: code,
            name: cell(row, iName),
            option: Value(cell(row, iOpt)),
            imageUrl: Value(img.isEmpty ? null : img),
          );
        }
        return byCode.values.toList();
      });

  /// 상품 탭 맨 아래에 상품 한 줄을 추가한다. 시트의 열 순서(머리글)에 맞춰 칸을 채운다.
  ///
  /// RAW 로 넣어서 사용자가 입력한 값이 수식(=, +, @ 등)으로 실행되지 않고,
  /// 숫자 바코드도 지수 표기 없이 글자 그대로 저장된다.
  Future<void> appendProduct(
    AppSettings s, {
    required String barcode,
    required String name,
    String option = '',
    String? imageUrl,
  }) =>
      _call((api) async {
        final tab = s.productTab!;
        final r = await api.spreadsheets.values.get(s.sheetId!, '${quoteTab(tab)}!1:1');
        final header = [
          for (final c in (r.values?.isNotEmpty ?? false) ? r.values!.first : const <Object?>[]) '${c ?? ''}'.trim()
        ];
        final iCode = _columnIndex(header, s.column('barcode'));
        final iName = _columnIndex(header, s.column('name'));
        final iOpt = _columnIndex(header, s.column('option'));
        final iImg = _columnIndex(header, s.column('image'));
        final iLabel = _columnIndex(header, s.column('label'));
        if (iCode < 0 || iName < 0) {
          throw SheetError('상품 탭에서 "${s.column('barcode')}" 또는 "${s.column('name')}" 열을 찾지 못했어요. '
              '설정 › 바꾸기에서 열 연결을 확인해 주세요.');
        }
        final width = [iCode, iName, iOpt, iImg, iLabel].reduce((a, b) => a > b ? a : b) + 1;
        final row = List<Object?>.filled(width, '');
        row[iCode] = barcode;
        row[iName] = name;
        if (iOpt >= 0) row[iOpt] = option;
        if (iImg >= 0 && imageUrl != null) row[iImg] = imageUrl;
        // 라벨 프린터용 "상품 / 옵션". 상품명 열과 같은 열이면 상품명을 덮어쓰지 않게 건너뛴다.
        if (iLabel >= 0 && iLabel != iName) row[iLabel] = AppConfig.labelName(name, option);

        await api.spreadsheets.values.append(
          ValueRange(values: [row]),
          s.sheetId!,
          '${quoteTab(tab)}!A1',
          valueInputOption: 'RAW',
          insertDataOption: 'INSERT_ROWS',
        );
      });

  /// 상품 탭에서 [barcode] 인 행의 이미지 칸을 [imageUrl] 로 바꾼다 (빈 문자열이면 지운다).
  Future<void> updateProductImage(AppSettings s, {required String barcode, required String imageUrl}) =>
      updateProduct(s, barcode: barcode, imageUrl: imageUrl);

  /// 상품 탭에서 [barcode] 인 행의 칸을 바꾼다. null 인 값은 그대로 둔다.
  /// 상품명과 옵션을 같이 주면 라벨 출력용 상품명("상품 / 옵션")도 맞춰 바꾼다.
  /// 같은 바코드가 여러 행이면 모두 바꾼다.
  Future<void> updateProduct(
    AppSettings s, {
    required String barcode,
    String? name,
    String? option,
    String? imageUrl,
  }) =>
      _call((api) async {
        final tab = s.productTab!;
        final r = await api.spreadsheets.values.get(s.sheetId!, quoteTab(tab));
        final rows = r.values ?? const <List<Object?>>[];
        final header = rows.isEmpty ? const <String>[] : [for (final c in rows.first) '${c ?? ''}'.trim()];
        final iCode = _columnIndex(header, s.column('barcode'));
        final iImg = _columnIndex(header, s.column('image'));
        final iName = _columnIndex(header, s.column('name'));
        final iOpt = _columnIndex(header, s.column('option'));
        final iLabel = _columnIndex(header, s.column('label'));
        if (imageUrl != null && iImg < 0) {
          throw SheetError('상품 탭에서 "${s.column('image')}" 열을 찾지 못했어요. 설정 › 바꾸기에서 이미지 열을 연결해 주세요.');
        }
        if (name != null && iName < 0) throw SheetError('상품 탭에서 "${s.column('name')}" 열을 찾지 못했어요.');
        if (iCode < 0) throw SheetError('상품 탭에서 "${s.column('barcode')}" 열을 찾지 못했어요.');

        // 바꿀 열 → 값
        final cells = <int, String>{
          if (name != null) iName: name,
          if (option != null && iOpt >= 0) iOpt: option,
          if (imageUrl != null) iImg: imageUrl,
          if (name != null && option != null && iLabel >= 0 && iLabel != iName)
            iLabel: AppConfig.labelName(name, option),
        };
        final data = <ValueRange>[
          for (var i = 1; i < rows.length; i++)
            if (iCode < rows[i].length && '${rows[i][iCode] ?? ''}'.trim() == barcode)
              for (final c in cells.entries)
                ValueRange(range: '${quoteTab(tab)}!${_columnLetter(c.key)}${i + 1}', values: [
                  [c.value]
                ]),
        ];
        if (data.isEmpty) throw const SheetError('시트에서 이 바코드를 찾지 못했어요. 상품 목록을 새로고침해 주세요.');
        await api.spreadsheets.values.batchUpdate(
          BatchUpdateValuesRequest(valueInputOption: 'RAW', data: data),
          s.sheetId!,
        );
      });

  /// 상품 탭에서 [barcode] 인 행을 지운다 (행 자체를 삭제해서 아래 행이 위로 올라온다).
  /// 같은 바코드가 여러 행이면 모두 지운다. 지운 행 수를 돌려준다.
  Future<int> deleteProduct(AppSettings s, {required String barcode}) => _call((api) async {
        final tab = s.productTab!;
        final meta = await api.spreadsheets.get(s.sheetId!, $fields: 'sheets.properties(sheetId,title)');
        final gid = meta.sheets
            ?.map((sh) => sh.properties)
            .firstWhere((p) => p?.title == tab, orElse: () => null)
            ?.sheetId;
        if (gid == null) throw const SheetError('상품 탭을 찾을 수 없어요. 탭을 다시 골라 주세요.');

        final r = await api.spreadsheets.values.get(s.sheetId!, quoteTab(tab));
        final rows = r.values ?? const <List<Object?>>[];
        final header = rows.isEmpty ? const <String>[] : [for (final c in rows.first) '${c ?? ''}'.trim()];
        final iCode = _columnIndex(header, s.column('barcode'));
        if (iCode < 0) throw SheetError('상품 탭에서 "${s.column('barcode')}" 열을 찾지 못했어요.');

        // 아래 행부터 지워야 위쪽 행 번호가 밀리지 않는다
        final targets = [
          for (var i = rows.length - 1; i >= 1; i--)
            if (iCode < rows[i].length && '${rows[i][iCode] ?? ''}'.trim() == barcode) i,
        ];
        if (targets.isEmpty) return 0;
        await api.spreadsheets.batchUpdate(
          BatchUpdateSpreadsheetRequest(requests: [
            for (final i in targets)
              Request(
                deleteDimension: DeleteDimensionRequest(
                  range: DimensionRange(sheetId: gid, dimension: 'ROWS', startIndex: i, endIndex: i + 1),
                ),
              ),
          ]),
          s.sheetId!,
        );
        return targets.length;
      });

  /// 0 → A, 25 → Z, 26 → AA
  static String _columnLetter(int index) {
    var n = index + 1;
    final b = StringBuffer();
    while (n > 0) {
      final r = (n - 1) % 26;
      b.write(String.fromCharCode(65 + r));
      n = (n - 1) ~/ 26;
    }
    return b.toString().split('').reversed.join();
  }

  static int _columnIndex(List<String> header, String name) => name.isEmpty ? -1 : header.indexOf(name);

  /// 기록 탭에 행을 덧붙인다. 탭이 비어 있으면 머리글부터 쓴다.
  Future<void> appendLogs(AppSettings s, List<ScanLog> logs) => _call((api) async {
        final tab = s.logTab!;
        final first = await api.spreadsheets.values.get(s.sheetId!, '${quoteTab(tab)}!A1:A1');
        final rows = <List<Object?>>[
          if (first.values == null || first.values!.isEmpty)
            ['시각', '종류', '바코드', '상품명', '옵션', '검수 기준 바코드', '작업자'],
          for (final l in logs)
            [
              _fmt(l.at),
              LogKind.parse(l.kind).label,
              // 숫자 바코드가 지수 표기로 바뀌지 않게 문자열로 고정
              "'${l.barcode}",
              l.name,
              l.option,
              l.expected == null ? '' : "'${l.expected}",
              l.worker,
            ],
        ];
        await api.spreadsheets.values.append(
          ValueRange(values: rows),
          s.sheetId!,
          '${quoteTab(tab)}!A:G',
          valueInputOption: 'USER_ENTERED',
          insertDataOption: 'INSERT_ROWS',
        );
      });

  /// 403/404 는 로그인 문제가 아니라 시트 쪽 문제라 다시 로그인시키지 않는다.
  static SheetError _toSheetError(DetailedApiRequestError e) {
    final msg = e.message ?? '';
    return switch (e.status) {
      403 => const SheetError('이 계정은 시트에 접근할 권한이 없어요. 시트를 이 구글 계정에 공유해 주세요.'),
      404 => const SheetError('시트를 찾을 수 없어요. 주소를 다시 확인해 주세요.'),
      400 when msg.contains('not supported for this document') =>
        const SheetError('엑셀(.xlsx) 파일은 읽을 수 없어요. 파일 › Google Sheets로 저장 후 그 주소를 써 주세요.'),
      400 when msg.contains('Unable to parse range') => const SheetError('탭 이름을 찾을 수 없어요. 탭을 다시 골라 주세요.'),
      429 => const SheetError('요청이 너무 많아요. 잠시 후 다시 시도해 주세요.'),
      _ => SheetError('시트 요청이 실패했어요 (${e.status}) $msg'),
    };
  }

  static String _fmt(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}
