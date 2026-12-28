import 'package:flutter/material.dart';

// Wraps any button or card. It shrinks a little while pressed, and lifts a little on hover (Chrome).
// It does not block taps, so the button or card still works as normal.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.lift = true});

  final Widget child;
  final bool lift;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scale = _down ? 0.97 : 1.0;
    final lift = (widget.lift && _hover && !_down) ? -3.0 : 0.0;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Listener(
        onPointerDown: (_) => setState(() => _down = true),
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, lift, 0)..scale(scale, scale),
          transformAlignment: Alignment.center,
          child: widget.child,
        ),
      ),
    );
  }
}
