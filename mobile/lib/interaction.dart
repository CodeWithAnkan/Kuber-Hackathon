import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show kTouchSlop, kPrimaryButton;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Keep the original Material gesture, focus, semantics and hit target.
/// Only the painted control moves, including for a very quick tap.
extension PressFeedback on Widget {
  Widget withPress() {
    final enabled = switch (this) {
      ButtonStyleButton b => b.enabled,
      IconButton b => b.onPressed != null,
      FloatingActionButton b => b.onPressed != null,
      InkWell b => b.onTap != null,
      ListTile b => b.enabled && b.onTap != null,
      SwitchListTile b => b.onChanged != null,
      CheckboxListTile b => b.onChanged != null,
      PopupMenuButton b => b.enabled,
      DropdownButton b => b.items?.isNotEmpty ?? false,
      DropdownButtonFormField b => b.enabled,
      ExpansionTile b => b.enabled,
      FilterChip b => b.onSelected != null,
      _ => true,
    };
    return _Press(enabled: enabled, child: this);
  }
}

class _Press extends StatefulWidget {
  const _Press({required this.enabled, required this.child});
  final bool enabled;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> with SingleTickerProviderStateMixin {
  // Hit testing visits a trailing icon before the row containing it.
  static final _claimed = <int>{};
  int? pointer;
  Offset origin = Offset.zero;
  late final AnimationController motion =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 85),
        reverseDuration: const Duration(milliseconds: 155),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && pointer == null)
          motion.reverse();
      });
  late final scale = Tween(
    begin: 1.0,
    end: .957,
  ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(motion);

  void down(PointerDownEvent e) {
    if (!widget.enabled ||
        pointer != null ||
        e.buttons != kPrimaryButton ||
        !_claimed.add(e.pointer))
      return;
    pointer = e.pointer;
    origin = e.position;
    if (!MediaQuery.disableAnimationsOf(context)) motion.forward();
  }

  void release(PointerEvent e, {bool tap = false}) {
    if (pointer != e.pointer) return;
    _claimed.remove(pointer);
    pointer = null;
    if (tap &&
        widget.enabled &&
        (e.position - origin).distance <= kTouchSlop &&
        (Offset.zero & context.size!).contains(e.localPosition)) {
      HapticFeedback.selectionClick();
      if (motion.isAnimating) return;
    }
    motion.reverse();
  }

  @override
  void dispose() {
    _claimed.remove(pointer);
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: down,
    onPointerMove: (e) {
      if ((e.position - origin).distance > kTouchSlop) release(e);
    },
    onPointerCancel: release,
    onPointerUp: (e) => release(e, tap: true),
    child: AnimatedBuilder(
      animation: scale,
      child: widget.child,
      builder: (_, child) => Transform.scale(
        scale: scale.value,
        transformHitTests: false,
        child: child,
      ),
    ),
  );
}

Widget? appBackButton(BuildContext context) =>
    ModalRoute.canPopOf(context) == true
    ? const BackButton().withPress()
    : null;

class PressMenuItem<T> extends PopupMenuItem<T> {
  const PressMenuItem({super.key, required super.value, required super.child});
  @override
  PopupMenuItemState<T, PressMenuItem<T>> createState() =>
      _PressMenuItemState<T>();
}

class _PressMenuItemState<T> extends PopupMenuItemState<T, PressMenuItem<T>> {
  @override
  Widget build(BuildContext context) => super.build(context).withPress();
}

/// Animate the backdrop with the route so dragging a sheet back down
/// restores the underlying screen at the same pace.
mixin GlassBarrier<T> on ModalRoute<T> {
  @override
  Widget buildModalBarrier() => AnimatedBuilder(
    animation: animation!,
    child: super.buildModalBarrier(),
    builder: (_, child) {
      final blur = 5.0 * Curves.easeOut.transform(animation!.value);
      return ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: child!,
        ),
      );
    },
  );
}
