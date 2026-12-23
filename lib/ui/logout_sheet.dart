import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'scan/scan_controller.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> showLogoutSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _LogoutSheet(),
    );

class _LogoutSheet extends ConsumerStatefulWidget {
  const _LogoutSheet();

  @override
  ConsumerState<_LogoutSheet> createState() => _LogoutSheetState();
}

class _LogoutSheetState extends ConsumerState<_LogoutSheet> {
  bool _busy = false;

  Future<void> _logout({required bool sendFirst}) async {
    setState(() => _busy = true);
    try {
      if (sendFirst) {
        await ref.read(syncServiceProvider).flushLogs();
      } else {
        await ref.read(databaseProvider).deletePendingLogs();
      }
      ref.invalidate(scanControllerProvider);
      await ref.read(authServiceProvider).signOut();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingCountProvider).value ?? 0;
    final email = ref.watch(currentUserProvider).value?.email ?? '';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('로그아웃할까요?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
          const SizedBox(height: 4),
          Text('$email에서 로그아웃해요.', style: const TextStyle(fontSize: 14, color: AppColors.sub2)),
          if (pending > 0) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: AppColors.amberSoft, borderRadius: BorderRadius.circular(10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.cloud_upload_outlined, color: AppColors.amber, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: '아직 시트로 보내지 않은 기록이 '),
                      TextSpan(text: '$pending건', style: const TextStyle(fontWeight: FontWeight.w700)),
                      const TextSpan(text: ' 있어요. 그냥 로그아웃하면 이 휴대폰에서 지워져요.'),
                    ]),
                    style: const TextStyle(fontSize: 13, color: AppColors.amber, height: 1.5),
                  ),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          if (pending > 0) ...[
            FilledButton(
              onPressed: _busy ? null : () => _logout(sendFirst: true),
              child: const Text('기록 보내고 로그아웃'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : () => _logout(sendFirst: false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                foregroundColor: AppColors.red,
              ),
              child: const Text('기록 지우고 로그아웃', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ] else
            FilledButton(
              onPressed: _busy ? null : () => _logout(sendFirst: false),
              child: const Text('로그아웃'),
            ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44), foregroundColor: AppColors.ink),
            child: const Text('취소'),
          ),
        ]),
      ),
    );
  }
}
