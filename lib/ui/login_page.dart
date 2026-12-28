import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../providers.dart';
import 'theme.dart';
import 'widgets.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).signIn();
    } on GoogleSignInException catch (e) {
      debugPrint('[login] ${e.code.name}: ${e.description} ${e.details ?? ''}');
      if (!mounted) return;
      // 스낵바는 금방 사라져서 오류 내용을 읽기 어렵다 → 닫을 때까지 남는 팝업으로 보여 준다
      await showAppDialog(
        context,
        icon: Icons.error_outline,
        tone: AppColors.red,
        toneSoft: AppColors.redSoft,
        title: '로그인하지 못했어요',
        body: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10)),
          child: SelectableText(
            '${e.code.name}${e.description == null ? '' : '\n${e.description}'}',
            textAlign: TextAlign.center,
            style: monoStyle(size: 12, color: AppColors.ink),
          ),
        ),
        message: e.code == GoogleSignInExceptionCode.canceled && e.description == null
            ? '로그인을 취소했어요. 다시 시도해 주세요.'
            // 일반 사용자는 Google Cloud 설정을 고칠 수 없으니 관리자에게 넘기게 한다
            : '관리자에게 문의해 주세요. 위 오류 내용을 함께 알려 주시면 빨리 해결할 수 있어요.',
      );
    } catch (e) {
      debugPrint('[login] $e');
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(color: AppColors.blue, borderRadius: BorderRadius.circular(18)),
                          child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 36),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('라벨 스캐너',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                      const SizedBox(height: 14),
                      const Text('라벨 프린터와 같은 구글 시트로\n상품을 조회하고 라벨을 검수해요',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15, height: 1.55, color: AppColors.sub2)),
                      const SizedBox(height: 28),
                      const AppCard(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('로그인하면 이렇게 써요',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub)),
                          SizedBox(height: 4),
                          _Perm(
                            icon: Icons.table_chart_outlined,
                            title: '구글 시트 읽기',
                            desc: '상품명, 옵션, 바코드, 이미지 불러오기',
                          ),
                          _Perm(
                            icon: Icons.format_list_bulleted,
                            title: '구글 시트에 쓰기',
                            desc: '조회·검수 기록을 기록 탭에 남기기',
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: const Icon(Icons.account_circle_outlined, size: 20),
                label: Text(_busy ? '로그인하는 중…' : 'Google 계정으로 로그인'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 10),
              const Text('회사 구글 계정으로 로그인하세요.\n등록된 계정만 시트에 접근할 수 있어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.sub)),
              const SizedBox(height: 28),
            ]),
          ),
        ),
      );
}

class _Perm extends StatelessWidget {
  const _Perm({required this.icon, required this.title, required this.desc});
  final IconData icon;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.divider))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: AppColors.green, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
            ]),
          ),
        ]),
      );
}
