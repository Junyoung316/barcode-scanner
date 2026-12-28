import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import '../data/auth.dart';
import '../data/settings.dart';
import '../data/sheets_repo.dart';
import '../providers.dart';
import 'theme.dart';
import 'widgets.dart';

/// 시트 바꾸기: 1) 시트 주소  2) 탭  3) 열 연결
///
/// 디자인에서는 드라이브 검색이었지만, 드라이브 권한(민감도가 더 높은 권한)을
/// 요청하지 않으려고 시트 주소를 붙여넣는 방식으로 만들었다.
class SheetPickerPage extends ConsumerStatefulWidget {
  const SheetPickerPage({super.key, this.firstRun = false});
  final bool firstRun;

  @override
  ConsumerState<SheetPickerPage> createState() => _SheetPickerPageState();
}

class _SheetPickerPageState extends ConsumerState<SheetPickerPage> {
  final _url = TextEditingController();
  SheetInfo? _info;
  String? _productTab;
  String? _logTab; // null = 기록 안 남김
  List<String> _headers = const [];
  final _cols = <String, String?>{};
  bool _busy = false;
  String? _error;

  static const _fields = [
    ('name', '상품명', true),
    ('option', '옵션', false),
    ('barcode', '상품 바코드', true),
    ('image', '이미지 URL', false),
    ('label', '라벨 출력용 상품명', false),
  ];

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider).value;
    if (s?.sheetId != null) {
      _url.text = s!.sheetId!;
      _productTab = s.productTab;
      _logTab = s.logTab;
      for (final f in _fields) {
        _cols[f.$1] = s.column(f.$1);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _load(keepSelection: true));
    }
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
    } on NeedsAuthorization {
      // 권한이 없으면 사용자 동작 안에서 다시 요청
      try {
        await ref.read(authServiceProvider).reauthorize();
        await fn();
      } catch (e) {
        _error = friendlyError(e);
      }
    } catch (e) {
      _error = friendlyError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool keepSelection = false}) => _run(() async {
        final id = parseSpreadsheetId(_url.text);
        if (id == null) throw const FormatException('시트 주소를 확인해 주세요. 브라우저 주소창의 링크를 그대로 붙여넣으면 돼요.');
        final info = await ref.read(sheetsRepoProvider).sheetInfo(id);
        _info = info;
        if (!keepSelection || !info.tabs.contains(_productTab)) {
          _productTab = info.tabs.isEmpty ? null : info.tabs.first;
        }
        if (!info.tabs.contains(_logTab)) _logTab = null;
        await _loadHeaders(keepSelection: keepSelection);
      });

  Future<void> _loadHeaders({bool keepSelection = false}) async {
    final info = _info;
    if (info == null || _productTab == null) return;
    _headers = (await ref.read(sheetsRepoProvider).headers(info.id, _productTab!)).where((h) => h.isNotEmpty).toList();
    for (final f in _fields) {
      final current = _cols[f.$1];
      if (keepSelection && current != null && _headers.contains(current)) continue;
      final def = AppConfig.defaultColumns[f.$1]!;
      _cols[f.$1] = _headers.contains(def) ? def : null;
    }
    // 상품명 열을 라벨용으로도 잡으면 등록할 때 상품명이 "상품 / 옵션" 으로 덮이므로 비운다
    if (_cols['label'] == _cols['name']) _cols['label'] = null;
  }

  bool get _canSave =>
      _info != null && _productTab != null && _cols['name'] != null && _cols['barcode'] != null && !_busy;

  Future<void> _save() => _run(() async {
        final info = _info!;
        final db = ref.read(databaseProvider);
        await db.setPrefs({
          PrefKeys.sheetId: info.id,
          PrefKeys.sheetTitle: info.title,
          PrefKeys.productTab: _productTab,
          PrefKeys.logTab: _logTab ?? '',
          for (final f in _fields)
            PrefKeys.column(f.$1): (f.$1 == 'label' && _cols['label'] == _cols['name']) ? '' : (_cols[f.$1] ?? ''),
        });
        final n = await ref.read(syncServiceProvider).refreshProducts();
        await ref.read(syncServiceProvider).tryFlush();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('상품 $n개를 불러왔어요')));
        if (!widget.firstRun) Navigator.of(context).pop();
      });

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(children: [
              if (!widget.firstRun) ...[
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.chevron_left, size: 18),
                  label: const Text('설정', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 10),
              ],
              Text(widget.firstRun ? '시트 연결하기' : '시트 바꾸기',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: [
              _Section(n: 1, title: '구글 시트 주소', children: [
                TextField(
                  controller: _url,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'https://docs.google.com/spreadsheets/d/…',
                    hintStyle: const TextStyle(fontSize: 13, color: AppColors.sub),
                    filled: true,
                    fillColor: AppColors.soft,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _load(),
                ),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _busy ? null : () => _load(), child: const Text('시트 불러오기')),
                if (info != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(color: AppColors.selected, borderRadius: BorderRadius.circular(8)),
                    child: Row(children: [
                      const Icon(Icons.radio_button_checked, color: AppColors.blue, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(info.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          Text('탭 ${info.tabs.length}개', style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                        ]),
                      ),
                    ]),
                  ),
                ],
              ]),
              if (info != null) ...[
                const SizedBox(height: 10),
                _Section(n: 2, title: '탭', children: [
                  _Picker<String?>(
                    label: '상품 정보',
                    value: _productTab,
                    items: [for (final t in info.tabs) (t, t)],
                    onChanged: (v) => _run(() async {
                      _productTab = v;
                      await _loadHeaders();
                    }),
                  ),
                  _Picker<String?>(
                    label: '기록 남길 곳',
                    value: _logTab,
                    items: [(null, '기록 안 남김'), for (final t in info.tabs) if (t != _productTab) (t, t)],
                    onChanged: (v) => setState(() => _logTab = v),
                  ),
                ]),
                const SizedBox(height: 10),
                _Section(n: 3, title: '열 연결', children: [
                  for (final f in _fields)
                    _Picker<String?>(
                      label: f.$2,
                      badge: (f.$1 == 'image' || f.$1 == 'label') ? '선택' : null,
                      value: _headers.contains(_cols[f.$1]) ? _cols[f.$1] : null,
                      items: [
                        (null, f.$3 ? '열 선택' : '없음'),
                        for (final h in _headers) (h, h),
                      ],
                      onChanged: (v) => setState(() => _cols[f.$1] = v),
                    ),
                  if (_cols['label'] != null && _cols['label'] == _cols['name'])
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('라벨 출력용 상품명은 상품명과 다른 열이어야 해요. 같은 열이면 채우지 않아요.',
                          style: TextStyle(fontSize: 12, color: AppColors.amber)),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('라벨 출력용 상품명은 상품을 등록할 때 "상품명 / 옵션"으로 채워져요.',
                          style: TextStyle(fontSize: 12, color: AppColors.sub)),
                    ),
                ]),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: const TextStyle(color: AppColors.red, fontSize: 13)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Column(children: [
              const Text('라벨 프린터도 같은 시트를 쓰고 있어요',
                  style: TextStyle(fontSize: 12, color: AppColors.sub)),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: _canSave ? _save : null,
                child: Text(_busy ? '불러오는 중…' : '이 시트 사용'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.n, required this.title, required this.children});
  final int n;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub)),
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      );
}

class _Picker<T> extends StatelessWidget {
  const _Picker({required this.label, required this.value, required this.items, required this.onChanged, this.badge});
  final String label;
  final String? badge;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 46),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.divider))),
        child: Row(children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          if (badge != null) ...[
            const SizedBox(width: 6),
            Tag(badge!, fg: AppColors.blue, bg: AppColors.blueSoft),
          ],
          const Spacer(),
          DropdownButton<T>(
            value: value,
            // 버튼 폭은 가장 긴 항목에 맞춰지므로, 고른 값이 짧아도 오른쪽(화살표 옆)에 붙게 한다
            alignment: AlignmentDirectional.centerEnd,
            underline: const SizedBox.shrink(),
            style: const TextStyle(fontSize: 14, color: AppColors.sub),
            items: [
              for (final (v, text) in items)
                DropdownMenuItem<T>(
                  value: v,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(text, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end),
                  ),
                ),
            ],
            onChanged: (v) => onChanged(v as T),
          ),
        ]),
      );
}
