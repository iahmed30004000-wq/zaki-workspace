import 'package:material_ui/material_ui.dart';

/// The site's sheet (`src/components/ui/sheet.tsx`) on the phone's two shapes (step 7k). Up to 768 points wide it is a bottom sheet of at most 85% of the
/// screen's height; from 768 up it is a panel of 28rem (448) from the END edge (the left in Arabic), the whole height. The look of both is the theme's
/// (`bottomSheetTheme`, step 7j). Every sheet of the app opens through [showZkSheet].
const double sheetMaxHeight = 0.85;

/// The width of the screen from which the sheet is a side panel (the site's `md` breakpoint).
const double sheetPanelFrom = 768;

/// The side panel's width: the site's `28rem`.
const double sheetPanelWidth = 448;

/// The room Material's grip takes above a sheet's words (`kMinInteractiveDimension`): inside the 85%.
const double _gripHeight = kMinInteractiveDimension;

/// Material's own widest bottom sheet, kept where the screen is wider than a phone but under [sheetPanelFrom].
const double _sheetMaxWidth = 640;

/// Opens [builder] as the site's sheet: a bottom sheet capped at 85% of the height, or a side panel on a wide screen. Same words as
/// `showModalBottomSheet` for what the app uses; returns what the sheet pops with, null when it was dismissed.
Future<T?> showZkSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = false,
  bool useRootNavigator = false,
}) {
  final size = MediaQuery.sizeOf(context);
  if (size.width >= sheetPanelFrom) return _showPanel<T>(context, builder, useRootNavigator);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    useRootNavigator: useRootNavigator,
    constraints: const BoxConstraints(maxWidth: _sheetMaxWidth),
    // The cap is 85% of the screen's height PLUS the keyboard: the sheets that hold a field pad themselves by the keyboard's height inside the sheet (the
    // route does not move for it), so the room for what is above the keyboard stays the 85%, never less (the review of step 7k).
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * sheetMaxHeight + MediaQuery.viewInsetsOf(ctx).bottom - (showDragHandle ? _gripHeight : 0)),
      child: builder(ctx),
    ),
  );
}

Future<T?> _showPanel<T>(BuildContext context, WidgetBuilder builder, bool useRootNavigator) {
  final theme = Theme.of(context).bottomSheetTheme;
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: theme.modalBarrierColor ?? Colors.black54,
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => _SidePanel(builder: builder),
    transitionBuilder: (ctx, animation, _, child) {
      // it comes in from the end of the line: from the left in Arabic
      final rtl = Directionality.of(ctx) == TextDirection.rtl;
      return SlideTransition(
        position: Tween<Offset>(begin: Offset(rtl ? -1 : 1, 0), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      );
    },
  );
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.builder});
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).bottomSheetTheme;
    final side = (t.shape is RoundedRectangleBorder ? (t.shape! as RoundedRectangleBorder).side : BorderSide.none);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(
        width: sheetPanelWidth,
        height: double.infinity,
        child: Material(
          color: t.modalBackgroundColor ?? t.backgroundColor,
          surfaceTintColor: Colors.transparent,
          elevation: t.modalElevation ?? 6,
          shadowColor: t.shadowColor,
          clipBehavior: Clip.antiAlias,
          // rounded-s-2xl with a border on the start side: the panel's edge toward the page
          shape: RoundedRectangleBorder(borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(16)), side: side),
          // the sheets that hold a field pad themselves by the keyboard (their contract as bottom sheets), so the panel adds nothing for it
          child: SafeArea(child: Builder(builder: builder)),
        ),
      ),
    );
  }
}
