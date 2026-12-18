import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 点击输入框以外的内容时收起软键盘。
///
/// 用根级 Listener 监听 pointer down，而不是 GestureDetector：
/// 按钮等子控件会赢得手势竞技场，父级 GestureDetector 的 onTap 不一定触发。
/// 这里判断命中路径是否落在 RenderEditable（文本输入区域）上：
/// 点在输入框内保持焦点，点在其它地方则主动 unfocus。
class KeyboardDismissOnTap extends StatelessWidget {
  const KeyboardDismissOnTap({super.key, required this.child});

  final Widget child;

  void _handlePointerDown(PointerDownEvent event) {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null) return;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    for (final entry in result.path) {
      if (entry.target is RenderEditable) return;
    }
    focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      child: child,
    );
  }
}
