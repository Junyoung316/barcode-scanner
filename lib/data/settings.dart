import '../config.dart';

/// Prefs 테이블의 키
class PrefKeys {
  static const sheetId = 'sheet.id';
  static const sheetTitle = 'sheet.title';
  static const productTab = 'sheet.productTab';
  static const logTab = 'sheet.logTab';
  static const lastSync = 'sheet.lastSync';
  static String column(String field) => 'col.$field';

  static const sound = 'scan.sound';
  static const vibrate = 'scan.vibrate';
  static const bluetooth = 'scan.bluetooth';
}

/// 설정 화면과 동기화에서 쓰는 값 묶음
class AppSettings {
  const AppSettings(this._raw);
  final Map<String, String> _raw;

  String? get sheetId => _raw[PrefKeys.sheetId];
  String get sheetTitle => _raw[PrefKeys.sheetTitle] ?? '';
  String? get productTab => _raw[PrefKeys.productTab];

  /// 비어 있으면 기록을 시트로 보내지 않는다.
  String? get logTab {
    final v = _raw[PrefKeys.logTab];
    return (v == null || v.isEmpty) ? null : v;
  }

  DateTime? get lastSync => DateTime.tryParse(_raw[PrefKeys.lastSync] ?? '');

  /// field: name / option / barcode / image → 시트의 열 이름
  String column(String field) => _raw[PrefKeys.column(field)] ?? AppConfig.defaultColumns[field]!;

  bool get sound => _raw[PrefKeys.sound] != 'false';
  bool get vibrate => _raw[PrefKeys.vibrate] != 'false';
  bool get bluetooth => _raw[PrefKeys.bluetooth] == 'true';

  bool get isSheetReady => sheetId != null && productTab != null;
}

/// 바코드 정리: 공백 · 줄바꿈을 없애고, 쿠팡 바코드처럼 "S + 숫자" 인데 s 가 소문자로 들어오면 대문자로 바꾼다.
/// 스캔 · 직접 입력 · 붙여넣기 등 바코드가 들어오는 모든 곳에서 쓴다 (조회와 시트에 같은 값이 들어가게).
String normalizeBarcode(String raw) {
  final v = raw.replaceAll(RegExp(r'\s'), '');
  return RegExp(r'^s\d+$').hasMatch(v) ? v.toUpperCase() : v;
}

/// 시트 주소(URL)나 ID 문자열에서 스프레드시트 ID 만 꺼낸다.
String? parseSpreadsheetId(String input) {
  // 터미널 등을 거쳐 복사하면 특수문자 앞에 \ 가 붙는 경우가 있다
  final s = input.trim().replaceAll(r'\', '');
  final m = RegExp(r'/spreadsheets/d/([a-zA-Z0-9-_]+)').firstMatch(s);
  if (m != null) return m.group(1);
  if (RegExp(r'^[a-zA-Z0-9-_]{20,}$').hasMatch(s)) return s;
  return null;
}
