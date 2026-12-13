import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/icon_catalog.dart';
import '../domain/models.dart';
import 'common.dart';

class IconPickerButton extends StatefulWidget {
  const IconPickerButton({
    super.key,
    required this.selected,
    required this.automatic,
    required this.onChanged,
  });

  final String? selected;
  final String automatic;
  final ValueChanged<String?>? onChanged;

  @override
  State<IconPickerButton> createState() => _IconPickerButtonState();
}

class _IconPickerButtonState extends State<IconPickerButton> {
  @override
  void initState() {
    super.initState();
    // Decode the first screen once per editor, after its first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final id in habitIcons.keys.take(35)) {
        precacheImage(actionImage(id), context);
      }
    });
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    // Dismissing the sheet returns null. Selecting automatic returns (id: null).
    final choice = await showModalBottomSheet<({String? id})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 540),
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) =>
          _IconPicker(selected: widget.selected, automatic: widget.automatic),
    );
    if (mounted && choice != null) widget.onChanged?.call(choice.id);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.selected ?? widget.automatic;
    return Semantics(
      value: habitIcons[id],
      child: IconButton.filledTonal(
        tooltip: '选择图标',
        onPressed: widget.onChanged == null ? null : _pick,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(56),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        icon: SizedBox.square(
          dimension: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              actionArt(id, size: 38),
              const Positioned(
                bottom: 4,
                right: 4,
                child: _Badge(Icons.expand_more_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: colors.primary),
      child: Icon(icon, color: colors.onPrimary, size: 16),
    );
  }
}

class _IconPicker extends StatefulWidget {
  const _IconPicker({required this.selected, required this.automatic});
  final String? selected;
  final String automatic;

  @override
  State<_IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<_IconPicker> {
  final search = TextEditingController();
  String group = '全部';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void choose(String? id) {
    if (ModalRoute.isCurrentOf(context) == true) {
      Navigator.pop(context, (id: id));
    }
  }

  List<String> _results(String query) {
    if (query.isNotEmpty) {
      final match = iconForName(query, HabitType.goal);
      return {
        if (match != 'goal') match,
        ...?iconGroups[query],
        for (final entry in habitIcons.entries)
          if (entry.value.contains(query) || entry.key.contains(query))
            entry.key,
      }.toList();
    }
    if (group != '全部') return iconGroups[group]!;
    final current = widget.selected ?? widget.automatic;
    return [current, ...habitIcons.keys.where((id) => id != current)];
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    final ids = _results(query);
    final theme = Theme.of(context);
    final font = MediaQuery.textScalerOf(context).scale(13);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .76,
          child: LayoutBuilder(
            builder: (context, box) {
              final compact =
                  MediaQuery.viewInsetsOf(context).bottom > 0 &&
                  box.maxHeight < 176 + 5 * font;
              final columns = math.max(
                1,
                box.maxWidth ~/ math.max(66, 3 * font + 20),
              );
              return Column(
                spacing: 8,
                children: [
                  if (!compact)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '选择图标',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        Semantics(
                          selected: widget.selected == null,
                          child: TextButton(
                            onPressed: () => choose(null),
                            child: const Text('自动匹配'),
                          ),
                        ),
                        IconButton(
                          tooltip: '关闭',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  TextField(
                    key: const ValueKey('icon-search'),
                    controller: search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '搜索图标',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清空搜索',
                              icon: const Icon(Icons.cancel_rounded),
                              onPressed: () => setState(search.clear),
                            ),
                    ),
                  ),
                  if (!compact && query.isEmpty)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final label in ['全部', ...iconGroups.keys])
                            ChoiceChip(
                              label: Text(label),
                              selected: group == label,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => group = label),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ids.isEmpty
                        ? const Center(child: Text('没有匹配的图标'))
                        : GridView.builder(
                            key: ValueKey((group, query)),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.only(bottom: 16),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: 4,
                                  mainAxisSpacing: 6,
                                  mainAxisExtent: 60 + font * 1.35,
                                ),
                            itemCount: ids.length,
                            itemBuilder: (_, index) =>
                                _option(ids[index], theme),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _option(String id, ThemeData theme) {
    final selected = id == (widget.selected ?? widget.automatic);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.secondaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: colors.primary, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          key: ValueKey('icon-$id'),
          borderRadius: radius,
          onTap: () => choose(id),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  actionArt(id, size: 36),
                  Text(
                    habitIcons[id]!,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.25,
                      color: selected
                          ? colors.onSecondaryContainer
                          : colors.onSurface,
                    ),
                  ),
                ],
              ),
              if (selected)
                const Positioned(
                  right: 4,
                  top: 4,
                  child: _Badge(Icons.check_rounded),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
