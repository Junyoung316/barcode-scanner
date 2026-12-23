import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/settings.dart';
import '../providers.dart';
import 'logout_sheet.dart';
import 'sheet_picker_page.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _loading = false;

  Future<void> _reload() async {
    setState(() => _loading = true);
    try {
      final n = await ref.read(syncServiceProvider).refreshProducts();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('상품 $n개를 불러왔어요')));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _ago(DateTime? t) {
    if (t == null) return '아직 안 불러옴';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return '방금 전';
    if (d.inHours < 1) return '${d.inMinutes}분 전';
    if (d.inDays < 1) return '${d.inHours}시간 전';
    return '${d.inDays}일 전';
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).value;
    final count = ref.watch(productCountProvider).value ?? 0;
    final user = ref.watch(currentUserProvider).value;
    final db = ref.read(databaseProvider);
    if (s == null) return const SizedBox.shrink();

    return ListView(padding: EdgeInsets.zero, children: [
      const PageHeader(title: '설정'),
      const SizedBox(height: 14),
      // 계정
      AppCard(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.blueSoft,
            foregroundImage: user?.photoUrl == null ? null : NetworkImage(user!.photoUrl!),
            child: Text(
              (user?.displayName?.isNotEmpty ?? false) ? user!.displayName!.characters.first : '?',
              style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user?.displayName ?? '', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Text(user?.email ?? '',
                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
            ]),
          ),
          OutlinedButton(
            onPressed: () => showLogoutSheet(context),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
            child: const Text('로그아웃'),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      // 시트
      AppCard(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.table_chart_outlined, color: AppColors.green, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  '구글 시트 · ${s.sheetTitle.isEmpty ? '-' : s.sheetTitle}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                Text('$count개 불러옴 · ${_ago(s.lastSync)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.sub)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _loading ? null : _reload,
                child: Text(_loading ? '불러오는 중…' : '다시 불러오기'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SheetPickerPage()),
                ),
                child: const Text('바꾸기…'),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          InfoRow(label: '상품 탭', value: s.productTab ?? '-'),
          InfoRow(label: '기록 남길 탭', value: s.logTab ?? '기록 안 남김', last: true),
        ]),
      ),
      const SizedBox(height: 12),
      // 스캔
      AppCard(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          _Toggle(
            label: '스캔 소리',
            desc: '일치와 불일치에 다른 소리',
            value: s.sound,
            onChanged: (v) => db.setPref(PrefKeys.sound, '$v'),
          ),
          _Toggle(
            label: '진동',
            desc: '불일치일 때 길게 진동',
            value: s.vibrate,
            onChanged: (v) => db.setPref(PrefKeys.vibrate, '$v'),
          ),
          _Toggle(
            label: '블루투스 스캐너',
            desc: '외부 스캐너 입력도 받기',
            value: s.bluetooth,
            onChanged: (v) => db.setPref(PrefKeys.bluetooth, '$v'),
          ),
          const InfoRow(label: '바코드 형식', value: 'EAN-13 · EAN-8 · CODE-128 · UPC-A', mono: true, last: true),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(18, 12, 18, 24),
        child: Text('라벨 프린터와 같은 시트를 읽어요. 상품 정보는 시트에서만 고쳐주세요.',
            style: TextStyle(fontSize: 12, color: AppColors.sub)),
      ),
    ]);
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.desc, required this.value, required this.onChanged});
  final String label;
  final String desc;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 60),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.divider))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
            ]),
          ),
          Switch(value: value, onChanged: onChanged),
        ]),
      );
}
