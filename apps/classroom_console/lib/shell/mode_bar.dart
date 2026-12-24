import 'package:flutter/material.dart';

import 'assets.dart';

/// List-view modes of the v11 Control window, in manual order [M46]. Only
/// the modes that are implemented are shown.
enum ShellMode {
  normal('mode_normal', 'Bình thường'),
  monitor('mode_monitor', 'Giám sát màn hình'),
  web('mode_web', 'Truy cập Internet'),
  application('mode_application', 'Kiểm soát ứng dụng'),
  device('mode_device', 'Thiết bị'),
  print('mode_print', 'Quản lý in'),
  audio('mode_audio', 'Âm thanh'),
  survey('mode_survey', 'Khảo sát'),
  qa('mode_qa', 'Hỏi đáp & Thi'),
  tech('mode_typing', 'Kỹ thuật & Giám sát');

  const ShellMode(this.icon, this.label);
  final String icon;
  final String label;

  static ShellMode fromId(Object? id) => ShellMode.values.firstWhere(
    (m) => m.name == id,
    orElse: () => ShellMode.normal,
  );
}

/// Vertical mode switcher on the left edge of the window.
class ShellModeBar extends StatelessWidget {
  const ShellModeBar({super.key, required this.mode, required this.onSelect});

  final ShellMode mode;
  final ValueChanged<ShellMode> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      color: const Color(0xff4a4f57),
      padding: const EdgeInsets.only(top: 4),
      child: SingleChildScrollView(
        child: Column(
          children: [
            for (final m in ShellMode.values)
              Tooltip(
                message: m.label,
                preferBelow: false,
                child: InkWell(
                  key: ValueKey('mode-${m.name}'),
                  onTap: () => onSelect(m),
                  child: Container(
                    width: 40,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: m == mode
                        ? const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xfff8a531), Color(0xffe0780a)],
                            ),
                          )
                        : null,
                    child: AssetIcon(ShellAssets.mode(m.icon), size: 24),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
