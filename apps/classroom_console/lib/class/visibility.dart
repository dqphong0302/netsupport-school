import 'package:flutter/widgets.dart';

import '../agent.dart';

/// Tells the agent while a Student's thumbnail is built on screen; lazy
/// grids and lists dispose items that scroll away (docs/39 B2).
class ThumbnailOnScreen extends StatefulWidget {
  const ThumbnailOnScreen({
    super.key,
    required this.agent,
    required this.id,
    required this.child,
  });

  final Agent agent;
  final String id;
  final Widget child;

  @override
  State<ThumbnailOnScreen> createState() => _ThumbnailOnScreenState();
}

class _ThumbnailOnScreenState extends State<ThumbnailOnScreen> {
  @override
  void initState() {
    super.initState();
    widget.agent.thumbnailShown(widget.id, true);
  }

  @override
  void didUpdateWidget(ThumbnailOnScreen old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      widget.agent.thumbnailShown(old.id, false);
      widget.agent.thumbnailShown(widget.id, true);
    }
  }

  @override
  void dispose() {
    widget.agent.thumbnailShown(widget.id, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
