import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'sketch.dart';

/// The drawing window (docs/38_BATCH5_SHOW_PLAN.md): an opaque whiteboard,
/// or a transparent always-on-top layer for annotating whatever the Teacher
/// shows. Both sit on the Teacher's screen, so a running Show carries them
/// to the Students with no protocol change.
class DrawWindow extends StatefulWidget {
  const DrawWindow({super.key, required this.annotate, this.onClose});

  final bool annotate;

  /// Defaults to closing this window process.
  final VoidCallback? onClose;

  @override
  State<DrawWindow> createState() => _DrawWindowState();
}

class _DrawWindowState extends State<DrawWindow> {
  final controller = SketchController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> close() async {
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    await windowManager.destroy();
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    final toolbar = SketchToolbar(controller: controller, onClose: close);
    return Material(
      color: widget.annotate ? Colors.transparent : Colors.white,
      child: Stack(
        children: [
          // A nearly invisible fill still receives the pointer everywhere.
          if (widget.annotate)
            const Positioned.fill(child: ColoredBox(color: Color(0x01000000))),
          Positioned.fill(child: SketchCanvas(controller: controller)),
          Positioned(top: 12, left: 0, right: 0, child: Center(child: toolbar)),
        ],
      ),
    );
  }
}

/// Sets up the native window before it is shown.
Future<void> prepareDrawWindow({required bool annotate}) async {
  if (!annotate) {
    await windowManager.maximize();
    return;
  }
  await windowManager.setAsFrameless();
  await windowManager.setHasShadow(false);
  await windowManager.setBackgroundColor(Colors.transparent);
  await windowManager.setAlwaysOnTop(true);
  await windowManager.maximize();
}
