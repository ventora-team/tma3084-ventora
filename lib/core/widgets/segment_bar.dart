import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

import 'package:mawar_cake_house/core/widgets/paper_card.dart';

/// The filter bar from the wireframes. It fills the width, and scrolls
/// sideways when the labels do not fit.
class SegmentBar extends StatelessWidget {
  const SegmentBar({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.light = false,
  });

  final List<String> labels;
  final String selected;
  final ValueChanged<String> onSelected;

  /// Cream bar with a dark selection (Orders). Otherwise the reverse (Menu).
  final bool light;

  @override
  Widget build(BuildContext context) {
    final bar = light ? const Color(0xFFF3E9E2) : kSurface;
    final active = light ? kSurface : kCream;
    return Material(
      color: bar,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final label in labels)
                    Semantics(
                      selected: label == selected,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => onSelected(label),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: label == selected ? active : null,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: (label == selected) == light
                                  ? kCream
                                  : kInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
