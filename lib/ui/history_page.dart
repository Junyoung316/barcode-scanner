import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/db.dart';
import '../providers.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Filter { all, verify, fail, lookup }

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  _Filter _filter = _Filter.all;
  bool _sending = false;

  bool _pass(LogKind k) => switch (_filter) {
        _Filter.all => true,
        _Filter.verify => k == LogKind.ok || k == LogKind.fail,
        _Filter.fail => k == LogKind.fail,
        _Filter.lookup => k == LogKind.lookup || k == LogKind.missing,
      };

  Future<void> _sendNow() async {
    setState(() => _sending = true);
    try {
      final n = await ref.read(syncServiceProvider).flushLogs();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? '보낼 기록이 없어요' : '$n건을 시트로 보냈어요')));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(logsProvider).value ?? const <ScanLog>[];
    final pending = ref.watch(pendingCountProvider).value ?? 0;
    final logTabSet = ref.watch(settingsProvider).value?.logTab != null;
    final shown = [for (final l in logs) if (_pass(LogKind.parse(l.kind))) l];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const PageHeader(title: '기록'),
      if (pending > 0)
        AppCard(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: AppColors.amberSoft, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.cloud_upload_outlined, color: AppColors.amber, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('시트 전송 대기 $pending건', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Text(logTabSet ? '연결되면 자동으로 보내요' : '설정에서 기록 남길 탭을 고르면 보내요',
                    style: const TextStyle(fontSize: 12, color: AppColors.sub)),
              ]),
            ),
            if (logTabSet)
              OutlinedButton(
                onPressed: _sending ? null : _sendNow,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                child: Text(_sending ? '보내는 중…' : '지금 보내기'),
              ),
          ]),
        ),
      Expanded(
        child: AppCard(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Segmented<_Filter>(
                dense: true,
                items: const [
                  (_Filter.all, '전체'),
                  (_Filter.verify, '검수'),
                  (_Filter.fail, '불일치'),
                  (_Filter.lookup, '조회'),
                ],
                value: _filter,
                onChanged: (f) => setState(() => _filter = f),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('기록이 없어요', style: TextStyle(color: AppColors.sub)))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final l = shown[i];
                        final newDay = i == 0 || !_sameDay(shown[i - 1].at, l.at);
                        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (newDay) _DayLabel(l.at),
                          _LogRow(log: l),
                        ]);
                      },
                    ),
            ),
          ]),
        ),
      ),
    ]);
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.day);
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = day.year == now.year && day.month == now.month && day.day == now.day;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Text(today ? '오늘' : DateFormat('M월 d일').format(day),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.sub)),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.log});
  final ScanLog log;

  @override
  Widget build(BuildContext context) {
    final kind = LogKind.parse(log.kind);
    final title = log.name.isEmpty
        ? '시트에 없는 바코드'
        : [log.name, if (log.option.isNotEmpty) log.option].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ground))),
      child: Row(children: [
        SizedBox(width: 48, child: Align(alignment: Alignment.centerLeft, child: Tag.forKind(kind))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            Text(
              '${log.barcode} · ${kind.label} · ${DateFormat('HH:mm').format(log.at)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.sub),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Text(log.synced ? '전송됨' : '대기',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: log.synced ? AppColors.sub : AppColors.amber,
            )),
      ]),
    );
  }
}
