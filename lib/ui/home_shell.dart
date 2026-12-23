import 'package:flutter/material.dart';

import 'history_page.dart';
import 'scan/scan_page.dart';
import 'settings_page.dart';
import 'theme.dart';

/// 하단 탭: 스캔 / 기록 / 설정
/// 카메라가 뒤에서 계속 켜져 있지 않도록 IndexedStack 대신 탭마다 새로 그린다.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: switch (_tab) {
            0 => const ScanPage(),
            1 => const HistoryPage(),
            _ => const SettingsPage(),
          },
        ),
        bottomNavigationBar: _BottomNav(index: _tab, onTap: (i) => setState(() => _tab = i)),
      );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.qr_code_scanner, '스캔'),
    (Icons.format_list_bulleted, '기록'),
    (Icons.settings_outlined, '설정'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: i == index ? AppColors.blue : Colors.transparent, width: 3),
                          ),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(_items[i].$1, color: i == index ? AppColors.blue : AppColors.sub),
                          const SizedBox(height: 3),
                          Text(_items[i].$2,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                                color: i == index ? AppColors.blue : AppColors.sub,
                              )),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}
