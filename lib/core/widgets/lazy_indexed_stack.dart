import 'package:flutter/widgets.dart';

/// Retains visited tabs without building unrelated dashboards at startup.
class LazyIndexedStack extends StatefulWidget {
  const LazyIndexedStack({
    super.key,
    required this.index,
    required this.builders,
  });
  final int index;
  final List<WidgetBuilder> builders;
  @override
  State<LazyIndexedStack> createState() => _LazyIndexedStackState();
}

class _LazyIndexedStackState extends State<LazyIndexedStack> {
  final _visited = <int>{};
  @override
  Widget build(BuildContext context) {
    assert(widget.index >= 0 && widget.index < widget.builders.length);
    _visited.add(widget.index);
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.builders.length; i++)
          _visited.contains(i)
              ? widget.builders[i](context)
              : const SizedBox.shrink(),
      ],
    );
  }
}
