import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A row of equal-width pills where exactly one is chosen (quality, playlist, theme).
///
/// The coloured pill slides to the chosen one, and a pill answers a finger at once: it
/// dips while pressed and the phone gives a small tick. That matters most for a pill that
/// opens something instead of becoming the chosen one ("Pick videos").
class PillRow<T> extends StatefulWidget {
  const PillRow({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  State<PillRow<T>> createState() => _PillRowState<T>();
}

class _PillRowState<T> extends State<PillRow<T>> {
  static const _slide = Duration(milliseconds: 280);
  static const _press = Duration(milliseconds: 110);

  /// The pill under the finger, if any.
  int? _pressed;

  void _tap(T value) {
    HapticFeedback.selectionClick();
    widget.onSelected(value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = widget.values.length;
    final chosen = widget.values.indexOf(widget.selected);
    final radius = BorderRadius.circular(15);

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          // The coloured pill, behind the labels. It slides instead of fading in place.
          if (chosen >= 0)
            Positioned.fill(
              child: AnimatedAlign(
                duration: _slide,
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional(
                  count > 1 ? -1 + 2 * chosen / (count - 1) : 0,
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / count,
                  heightFactor: 1,
                  child: AnimatedScale(
                    duration: _press,
                    scale: _pressed == chosen ? 0.96 : 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: radius,
                        boxShadow: [
                          BoxShadow(
                            color: scheme.primary.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final (i, v) in widget.values.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == chosen,
                    label: widget.label(v),
                    onTap: () => _tap(v),
                    excludeSemantics: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: radius,
                        onTap: () => _tap(v),
                        onHighlightChanged: (down) => setState(() {
                          if (down) {
                            _pressed = i;
                          } else if (_pressed == i) {
                            _pressed = null;
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: AnimatedScale(
                            duration: _press,
                            scale: _pressed == i ? 0.94 : 1,
                            child: AnimatedDefaultTextStyle(
                              duration: _slide,
                              curve: Curves.easeOutCubic,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DefaultTextStyle.of(context).style.copyWith(
                                fontWeight: FontWeight.w700,
                                color: i == chosen
                                    ? scheme.onPrimary
                                    : _pressed == i
                                        ? scheme.onSurface
                                        : scheme.onSurfaceVariant,
                              ),
                              child: Text(widget.label(v)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
