import 'package:material_ui/material_ui.dart';

import 'size_reporter.dart';

/// A page whose head floats in glass over what scrolls — one task (docs/flutter/GLASS.md).
///
/// * The head is drawn OVER the page, outside the list, as the conversation's and «مهامي»'s are: the stretch of a pull past the end moves the page,
///   never the head.
/// * The list keeps a PINNED room of the head's measured height at its top, so whatever is brought into sight — a field that takes the keyboard, a
///   part the page scrolls to — stops below the head instead of behind it (`RenderViewport.getOffsetToReveal` leaves the pinned room out), and
///   what scrolls runs under that empty room, behind the head's glass.
/// * A write on its way is a thin bar just under the head, over the page: the page does not move for it.
class GlassHeadedPage extends StatefulWidget {
  const GlassHeadedPage({super.key, required this.head, required this.slivers, required this.onRefresh, this.scrollKey, this.busy = false});

  final Widget head;
  final List<Widget> slivers;
  final Future<void> Function() onRefresh;
  final Key? scrollKey;
  final bool busy;

  @override
  State<GlassHeadedPage> createState() => _GlassHeadedPageState();
}

class _GlassHeadedPageState extends State<GlassHeadedPage> {
  /// The head's height, measured: the list's pinned room and the pull-down spinner start under it.
  double _top = 0;

  @override
  Widget build(BuildContext context) => Stack(
        children: <Widget>[
          Positioned.fill(
            child: RefreshIndicator(
              edgeOffset: _top,
              onRefresh: widget.onRefresh,
              child: CustomScrollView(
                key: widget.scrollKey,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: <Widget>[
                  PinnedHeaderSliver(child: SizedBox(height: _top)),
                  ...widget.slivers,
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SizeReporter(
              onSize: (size) {
                if ((size.height - _top).abs() > 0.5 && mounted) setState(() => _top = size.height);
              },
              child: widget.head,
            ),
          ),
          if (widget.busy)
            Positioned(
              key: const Key('page-busy'),
              top: _top,
              left: 24,
              right: 24,
              child: ClipRRect(borderRadius: BorderRadius.circular(2), child: const LinearProgressIndicator(minHeight: 2)),
            ),
        ],
      );
}
