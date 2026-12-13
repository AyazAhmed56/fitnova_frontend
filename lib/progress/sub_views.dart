import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Splits a tab into short pages chosen by chips, so nothing needs a long
/// scroll.
class SubViews extends StatefulWidget {
  final Map<String, List<Widget> Function()> views;
  final Future<void> Function()? onRefresh;

  const SubViews(this.views, {super.key, this.onRefresh});

  @override
  State<SubViews> createState() => _SubViewsState();
}

class _SubViewsState extends State<SubViews>
    with AutomaticKeepAliveClientMixin {
  late String _selected = widget.views.keys.first;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final list = ListView(
      key: ValueKey(_selected),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: widget.views[_selected]!(),
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final name in widget.views.keys)
                ChoiceChip(
                  label: Text(name),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  selected: name == _selected,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: name == _selected ? Colors.white : AppColors.ink,
                  ),
                  onSelected: (_) => setState(() => _selected = name),
                ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: widget.onRefresh == null
                ? list
                : RefreshIndicator(
                    key: ValueKey(_selected),
                    onRefresh: widget.onRefresh!,
                    child: list,
                  ),
          ),
        ),
      ],
    );
  }
}
