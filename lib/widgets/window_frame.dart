import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/ichino_theme.dart';

/// True on desktop when running outside the Flutter test harness.
final bool kCustomWindowFrame =
    !kIsWeb &&
    (Platform.isWindows || Platform.isMacOS || Platform.isLinux) &&
    !Platform.environment.containsKey('FLUTTER_TEST');

const double kWindowCapsuleTop = 12;
const double kWindowCapsuleEnd = 20;
const double kWindowCapsuleHeight = 40;
const double kWindowCapsuleButtonWidth = 46;
const double kWindowCapsuleGripWidth = 16;

/// Top padding pages use on desktop so their first row clears the capsule.
const double kInlineChromeInset = kWindowCapsuleTop + kWindowCapsuleHeight + 4;

/// Width reserved on the trailing edge for the capsule and its drag grip.
const double kInlineChromeReservedWidth =
    kWindowCapsuleEnd + kWindowCapsuleGripWidth + kWindowCapsuleButtonWidth * 3;

/// Strips the native title bar before Flutter's first frame. The Windows and
/// Linux runners show the window after the first frame; macOS uses the same
/// window_manager path and keeps its native window shadow.
Future<void> initWindowFrame() async {
  if (!kCustomWindowFrame) return;
  try {
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      title: 'Ichino 2.0.0',
      size: Size(1360, 880),
      minimumSize: Size(512, 620),
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
    );
    await windowManager.waitUntilReadyToShow(options);
    if (Platform.isWindows) {
      await windowManager.setAsFrameless();
      await windowManager.setHasShadow(true);
    }
  } on Object catch (error) {
    debugPrint('Ichino window frame init failed: $error');
  }
}

/// Wraps the whole MaterialApp content with the inline desktop window frame.
///
/// The page keeps the full window; the capsule floats at the top-right as the
/// drag / double-click area and the minimize / maximize / close controls.
class WindowFrame extends StatefulWidget {
  const WindowFrame({super.key, required this.child});

  final Widget child;

  @override
  State<WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<WindowFrame> with WindowListener {
  bool _maximized = false;
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    if (!kCustomWindowFrame) return;
    windowManager.addListener(this);
    unawaited(_syncMaximized());
  }

  Future<void> _syncMaximized() async {
    try {
      final value = await windowManager.isMaximized();
      if (!mounted || value == _maximized) return;
      setState(() => _maximized = value);
    } on Object {
      // The window may be gone while a hot restart tears the old engine down.
    }
  }

  @override
  void dispose() {
    if (kCustomWindowFrame) windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _maximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _maximized = false);
  }

  @override
  void onWindowEnterFullScreen() {
    if (mounted) setState(() => _fullScreen = true);
  }

  @override
  void onWindowLeaveFullScreen() {
    if (mounted) setState(() => _fullScreen = false);
  }

  Future<void> _minimize() async {
    try {
      await windowManager.minimize();
    } on Object {
      // Ignore: the window may be gone mid-teardown.
    }
  }

  Future<void> _toggleMaximize() async {
    try {
      if (await windowManager.isMaximized()) {
        await windowManager.unmaximize();
      } else {
        await windowManager.maximize();
      }
    } on Object {
      // Ignore: the window may be gone mid-teardown.
    }
  }

  Future<void> _close() async {
    try {
      await windowManager.close();
    } on Object {
      try {
        await windowManager.destroy();
      } on Object {
        // Ignore: the window may be gone mid-teardown.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kCustomWindowFrame) return widget.child;
    final content = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (MediaQuery.sizeOf(context).width >= 1040)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: kInlineChromeInset,
            child: DragToMoveArea(child: const SizedBox.expand()),
          ),
        Positioned(
          top: kWindowCapsuleTop,
          right: kWindowCapsuleEnd,
          child: _InlineWindowCapsule(
            maximized: _maximized || _fullScreen,
            onMinimize: _minimize,
            onToggleMaximize: _toggleMaximize,
            onClose: _close,
          ),
        ),
      ],
    );
    if (Platform.isWindows || Platform.isLinux) {
      return DragToResizeArea(
        resizeEdgeSize: 7,
        enableResizeEdges: _maximized || _fullScreen
            ? const <ResizeEdge>[]
            : null,
        child: content,
      );
    }
    return content;
  }
}

class _InlineWindowCapsule extends StatelessWidget {
  const _InlineWindowCapsule({
    required this.maximized,
    required this.onMinimize,
    required this.onToggleMaximize,
    required this.onClose,
  });

  final bool maximized;
  final Future<void> Function() onMinimize;
  final Future<void> Function() onToggleMaximize;
  final Future<void> Function() onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(kWindowCapsuleHeight / 2);
    return DragToMoveArea(
      child: SizedBox(
        height: kWindowCapsuleHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const MouseRegion(
              cursor: SystemMouseCursors.move,
              child: SizedBox(
                width: kWindowCapsuleGripWidth,
                height: kWindowCapsuleHeight,
              ),
            ),
            // Reading and blurring the background every frame is expensive on low-end devices
            // and software renderers. A translucent pill gives a similar effect at lower cost.
            ClipRRect(
              borderRadius: radius,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surface.withValues(alpha: 0.95),
                  borderRadius: radius,
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _CaptionButton(
                      glyph: _CaptionGlyph.minimize,
                      label: 'Minimize',
                      onPressed: onMinimize,
                    ),
                    _CaptionButton(
                      glyph: maximized
                          ? _CaptionGlyph.restore
                          : _CaptionGlyph.maximize,
                      label: maximized ? 'Restore window' : 'Maximize',
                      onPressed: onToggleMaximize,
                    ),
                    _CaptionButton(
                      glyph: _CaptionGlyph.close,
                      label: 'Close window',
                      destructive: true,
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _CaptionGlyph {
  minimize(Symbols.remove_rounded),
  maximize(Symbols.crop_square_rounded),
  restore(Symbols.filter_none_rounded),
  close(Symbols.close_rounded);

  const _CaptionGlyph(this.symbol);

  final IconData symbol;
}

class _CaptionButton extends StatefulWidget {
  const _CaptionButton({
    required this.glyph,
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  final _CaptionGlyph glyph;
  final String label;
  final Future<void> Function() onPressed;
  final bool destructive;

  @override
  State<_CaptionButton> createState() => _CaptionButtonState();
}

class _CaptionButtonState extends State<_CaptionButton> {
  bool _hovering = false;
  bool _pressing = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hoverFill = widget.destructive
        ? scheme.error
        : scheme.onSurface.withValues(alpha: 0.07);
    final pressedFill = widget.destructive
        ? scheme.error.withValues(alpha: 0.82)
        : scheme.onSurface.withValues(alpha: 0.13);
    final fill = _pressing
        ? pressedFill
        : (_hovering ? hoverFill : Colors.transparent);
    final glyphColor = widget.destructive && (_hovering || _pressing)
        ? scheme.onError
        : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() {
          _hovering = false;
          _pressing = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressing = true),
          onTapUp: (_) => setState(() => _pressing = false),
          onTapCancel: () => setState(() => _pressing = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: kWindowCapsuleButtonWidth,
            height: kWindowCapsuleHeight,
            color: fill,
            alignment: Alignment.center,
            child: IchinoUiStyleScope.isGoogleEra(context)
                ? Icon(widget.glyph.symbol, size: 18, color: glyphColor)
                : CustomPaint(
                    size: const Size.square(18),
                    painter: _CaptionGlyphPainter(
                      glyph: widget.glyph,
                      color: glyphColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _CaptionGlyphPainter extends CustomPainter {
  const _CaptionGlyphPainter({required this.glyph, required this.color});

  final _CaptionGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    switch (glyph) {
      case _CaptionGlyph.minimize:
        canvas.drawLine(
          Offset(cx - 4.5, cy + 0.5),
          Offset(cx + 4.5, cy + 0.5),
          stroke,
        );
      case _CaptionGlyph.maximize:
        canvas.drawRect(
          Rect.fromLTRB(cx - 4.5, cy - 4.5, cx + 4.5, cy + 4.5),
          stroke,
        );
      case _CaptionGlyph.restore:
        final back = Path()
          ..moveTo(cx - 1.5, cy - 7.5)
          ..lineTo(cx + 7.5, cy - 7.5)
          ..lineTo(cx + 7.5, cy + 1.5);
        canvas.drawPath(back, stroke);
        canvas.drawRect(
          Rect.fromLTRB(cx - 7.5, cy - 1.5, cx + 1.5, cy + 7.5),
          stroke,
        );
      case _CaptionGlyph.close:
        canvas.drawLine(
          Offset(cx - 4.5, cy - 4.5),
          Offset(cx + 4.5, cy + 4.5),
          stroke,
        );
        canvas.drawLine(
          Offset(cx + 4.5, cy - 4.5),
          Offset(cx - 4.5, cy + 4.5),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _CaptionGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
