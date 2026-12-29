import 'package:flutter/material.dart';

/// Capsule slide-to-confirm pill inspired by the onboarding and login mockups.
/// Supports horizontal dragging as well as direct tap for quick interaction and tests.
class SlideActionPill extends StatefulWidget {
  const SlideActionPill({
    super.key,
    required this.label,
    required this.onComplete,
    this.thumbIcon = Icons.check,
    this.busy = false,
  });

  final String label;
  final VoidCallback onComplete;
  final IconData thumbIcon;
  final bool busy;

  @override
  State<SlideActionPill> createState() => _SlideActionPillState();
}

class _SlideActionPillState extends State<SlideActionPill> {
  double _dragFraction = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final trackColor = isDark ? const Color(0xFF282A2F) : const Color(0xFFE7E2DA);
    final thumbColor = isDark ? const Color(0xFF181A1F) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF181A1F);

    return LayoutBuilder(
      builder: (context, constraints) {
        const height = 58.0;
        const padding = 5.0;
        const thumbSize = height - padding * 2;
        final maxTravel = (constraints.maxWidth - thumbSize - padding * 2).clamp(1.0, double.infinity);

        return Semantics(
          button: true,
          label: widget.label,
          child: Material(
            color: trackColor,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: widget.busy ? null : widget.onComplete,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: widget.busy
                    ? null
                    : (details) {
                        setState(() {
                          _dragFraction = (_dragFraction + details.delta.dx / maxTravel).clamp(0.0, 1.0);
                        });
                      },
                onHorizontalDragEnd: widget.busy
                    ? null
                    : (_) {
                        final trigger = _dragFraction >= 0.55;
                        setState(() => _dragFraction = 0);
                        if (trigger) widget.onComplete();
                      },
                onHorizontalDragCancel: () => setState(() => _dragFraction = 0),
                child: SizedBox(
                  height: height,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 56),
                        child: Text(
                          widget.busy ? 'Please wait...' : widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 18,
                        child: Text(
                          '>>>',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: textColor.withValues(alpha: 0.45),
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Positioned(
                        left: padding + maxTravel * _dragFraction,
                        child: Container(
                          width: thumbSize,
                          height: thumbSize,
                          decoration: BoxDecoration(
                            color: thumbColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: widget.busy
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(widget.thumbIcon, size: 20, color: textColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
