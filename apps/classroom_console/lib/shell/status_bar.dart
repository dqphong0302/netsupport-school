import 'package:flutter/material.dart';

/// Bottom status bar: text segments separated by sunken dividers, plus
/// optional controls at the right end.
class ShellStatusBar extends StatelessWidget {
  const ShellStatusBar({
    super.key,
    required this.segments,
    this.trailing = const [],
  });

  final List<Widget> segments;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      decoration: const BoxDecoration(
        color: Color(0xffeef1f5),
        border: Border(top: BorderSide(color: Color(0xffc3ccd8))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 11.5, color: Color(0xff1f2a37)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        child: Row(
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              if (i > 0)
                const VerticalDivider(
                  width: 17,
                  indent: 5,
                  endIndent: 5,
                  color: Color(0xffb9c3d1),
                ),
              i == 0
                  ? Expanded(flex: 3, child: segments[i])
                  : Flexible(child: segments[i]),
            ],
            ...trailing,
          ],
        ),
      ),
    );
  }
}
