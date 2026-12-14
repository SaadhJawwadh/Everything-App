import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../screens/app_lock_screen.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    autoStart: false,
  );
  bool _hasScanned = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initScannerWithScopedPermissionLock());
  }

  Future<void> _initScannerWithScopedPermissionLock() async {
    try {
      final status = await Permission.camera.status;
      if (!status.isGranted) {
        await AppLockScreen.withLockIgnored(() => Permission.camera.request());
      }
    } catch (_) {
      // Fall back to MobileScanner's own permission handling / errorBuilder
    }
    if (!mounted) return;
    try {
      await _controller.start();
    } catch (_) {
      // Handled by MobileScanner.errorBuilder
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            errorBuilder: (context, error, child) {
              final theme = Theme.of(context);
              final colorScheme = theme.colorScheme;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppLayout.spaceL),
                  child: AppCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.no_photography_rounded,
                          size: 48,
                          color: colorScheme.error,
                        ),
                        const SizedBox(height: AppLayout.spaceM),
                        Text(
                          'Camera Unavailable',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: AppLayout.spaceXS),
                        Text(
                          error.errorDetails?.message ??
                              'Grant camera permission in Settings or enter the 6-digit pair code and IP address manually.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: AppLayout.spaceM),
                        FilledButton.tonalIcon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.keyboard_rounded),
                          label: const Text('Enter IP & Code Manually'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
            onDetect: (capture) {
              if (_hasScanned) return;
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                final String? rawValue = barcode.rawValue;
                if (rawValue != null && rawValue.isNotEmpty) {
                  _hasScanned = true;
                  Navigator.pop(context, rawValue);
                  break;
                }
              }
            },
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: CustomScrollView(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              slivers: [
                ExpressiveSliverAppBar(
                  titleText: 'Scan Pair QR Code',
                  showBackButton: true,
                ),
              ],
            ),
          ),
          // Viewfinder cutout scrim + precision corner reticles (keeps single Positioned in Stack)
          IgnorePointer(
            child: SizedBox.expand(
              child: CustomPaint(
                painter: _ScannerReticlePainter(
                  accentColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerReticlePainter extends CustomPainter {
  final Color accentColor;

  _ScannerReticlePainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final frameRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: 240,
      height: 240,
    );
    final frameRRect = RRect.fromRectAndRadius(frameRect, const Radius.circular(20));
    final cutoutPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(frameRRect);

    canvas.drawPath(
      cutoutPath,
      Paint()..color = Colors.black.withValues(alpha: 0.42),
    );

    final borderPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    const corner = 28.0;
    const r = 18.0;
    // Top-left bracket
    canvas.drawPath(
      Path()
        ..moveTo(frameRect.left, frameRect.top + corner)
        ..lineTo(frameRect.left, frameRect.top + r)
        ..quadraticBezierTo(frameRect.left, frameRect.top, frameRect.left + r, frameRect.top)
        ..lineTo(frameRect.left + corner, frameRect.top),
      borderPaint,
    );
    // Top-right bracket
    canvas.drawPath(
      Path()
        ..moveTo(frameRect.right - corner, frameRect.top)
        ..lineTo(frameRect.right - r, frameRect.top)
        ..quadraticBezierTo(frameRect.right, frameRect.top, frameRect.right, frameRect.top + r)
        ..lineTo(frameRect.right, frameRect.top + corner),
      borderPaint,
    );
    // Bottom-left bracket
    canvas.drawPath(
      Path()
        ..moveTo(frameRect.left, frameRect.bottom - corner)
        ..lineTo(frameRect.left, frameRect.bottom - r)
        ..quadraticBezierTo(frameRect.left, frameRect.bottom, frameRect.left + r, frameRect.bottom)
        ..lineTo(frameRect.left + corner, frameRect.bottom),
      borderPaint,
    );
    // Bottom-right bracket
    canvas.drawPath(
      Path()
        ..moveTo(frameRect.right - corner, frameRect.bottom)
        ..lineTo(frameRect.right - r, frameRect.bottom)
        ..quadraticBezierTo(frameRect.right, frameRect.bottom, frameRect.right, frameRect.bottom - r)
        ..lineTo(frameRect.right, frameRect.bottom - corner),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerReticlePainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
