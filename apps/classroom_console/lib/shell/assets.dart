import 'package:flutter/material.dart';

/// Paths of the v11-style artwork in `assets/` (docs/33_UI_ASSETS.md).
/// Flutter picks the `2.0x/` variant on HiDPI screens by itself.
class ShellAssets {
  static String toolbar(String name) => 'assets/toolbar/$name.png';
  static String mode(String name) => 'assets/mode/$name.png';
  static String menu(String name) => 'assets/menu/$name.png';
  static String view(String name) => 'assets/view/$name.png';
  static String tutorToolbar(String name) => 'assets/tutor_toolbar/$name.png';
  static String brand(String name) => 'assets/brand/$name.png';

  /// Badges exist at 12 px (base) and 16 px.
  static String badge(String name, {int size = 12}) => size == 12
      ? 'assets/badge/$name.png'
      : 'assets/badge/sizes/$size/$name.png';

  /// Student avatars and group icons: the base folder holds 16 px, except
  /// the custom avatars whose smallest drawn size is 48 px.
  static String student(String name, int size) {
    final base = name.startsWith('student_custom_') ? 48 : 16;
    return size == base
        ? 'assets/student/$name.png'
        : 'assets/student/sizes/$size/$name.png';
  }
}

const _greyscale = ColorFilter.matrix([
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);

/// A drawn icon; disabled icons are greyed and faded like v11's toolbar.
class AssetIcon extends StatelessWidget {
  const AssetIcon(this.path, {super.key, this.size = 32, this.enabled = true});

  final String path;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      path,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
    );
    if (enabled) return image;
    return Opacity(
      opacity: 0.4,
      child: ColorFiltered(colorFilter: _greyscale, child: image),
    );
  }
}
