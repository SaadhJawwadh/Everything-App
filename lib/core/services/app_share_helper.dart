import 'package:flutter/widgets.dart';

/// Cross-platform helper for safe [Share.share] / [Share.shareXFiles] anchor origins.
///
/// iPadOS requires a non-null, non-zero `sharePositionOrigin` for UIPopoverPresentationController;
/// omitting it throws a `PlatformException` or crashes the share sheet.
class AppShareHelper {
  AppShareHelper._();

  static Rect shareOriginFromContext(BuildContext? context) {
    if (context != null) {
      final renderObject = context.findRenderObject();
      if (renderObject is RenderBox && renderObject.hasSize) {
        final offset = renderObject.localToGlobal(Offset.zero);
        final size = renderObject.size;
        if (size.width > 0 && size.height > 0) {
          return offset & size;
        }
      }
      final mediaSize = MediaQuery.maybeSizeOf(context);
      if (mediaSize != null && mediaSize.width > 0 && mediaSize.height > 0) {
        return Rect.fromCenter(
          center: Offset(mediaSize.width / 2, mediaSize.height / 2),
          width: 1,
          height: 1,
        );
      }
    }
    return const Rect.fromLTWH(0, 0, 1, 1);
  }
}
