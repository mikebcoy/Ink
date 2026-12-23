import 'package:flutter/material.dart';
import 'filereadf.dart';

typedef TimeViewTapCallback =
    Future<void> Function(Map<String, dynamic> entry, int originalIndex);
typedef TimeViewLongPressCallback =
    Future<void> Function(Map<String, dynamic> entry, int originalIndex);

/// TimeViewList 显示按时间排序的所有Ink
class TimeViewList extends StatelessWidget {
  final List<Map<String, dynamic>> entries;
  final TimeViewTapCallback? onTap;
  final TimeViewLongPressCallback? onLongPress;
  final bool reverseOrder; // 如果 true 则将默认排序反转
  final bool inBatchMode; // 是否为批量选择模式
  final Set<String>? selectedIds; // 已选择的 id 集合（由父级维护）
  final void Function(String id)? onToggleSelection; // 切换某个 id 的选中状态

  const TimeViewList({
    super.key,
    this.entries = const [],
    this.onTap,
    this.onLongPress,
    this.reverseOrder = false,
    this.inBatchMode = false,
    this.selectedIds,
    this.onToggleSelection,
  });

  DateTime? _tryParseTime(String? s) {
    if (s == null) return null;
    try {
      return DateTime.parse(s);
    } catch (_) {
      // 尝试解析常见格式: yyyy-MM-dd 或 yyyy/MM/dd
      try {
        final norm = s.replaceAll('/', '-');
        return DateTime.parse(norm);
      } catch (_) {
        return null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 创建带原始索引的副本
    final listWithIndex = <MapEntry<int, Map<String, dynamic>>>[];
    for (int i = 0; i < entries.length; i++) {
      listWithIndex.add(MapEntry(i, entries[i]));
    }

    listWithIndex.sort((a, b) {
      final ta = _tryParseTime(a.value['time']?.toString());
      final tb = _tryParseTime(b.value['time']?.toString());
      if (ta == null && tb == null) return 0;
      if (ta == null) return 1; // 无时间排后
      if (tb == null) return -1;
      // 默认是倒序（最新在前），如果 reverseOrder 为 true 则取相反
      final cmp = tb.compareTo(ta);
      return reverseOrder ? -cmp : cmp;
    });

    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: listWithIndex.length,
        itemBuilder: (context, idx) {
          final originalIndex = listWithIndex[idx].key;
          final item = listWithIndex[idx].value;
          final id = item['id']?.toString() ?? originalIndex.toString();
          final selected = selectedIds?.contains(id) ?? false;
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: ListTile(
              leading: inBatchMode
                  ? Theme(
                      data: Theme.of(context).copyWith(
                        checkboxTheme: CheckboxThemeData(
                          fillColor: WidgetStateProperty.resolveWith(
                            (states) => Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      child: Checkbox(
                        value: selected,
                        onChanged: (_) {
                          if (onToggleSelection != null) onToggleSelection!(id);
                        },
                      ),
                    )
                  : null,
              title: Text(
                item['title']?.toString() ?? '(无标题)',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),

              subtitle: Text(
                formatIsoForDisplay(item['time']?.toString() ?? ''),
              ),
              onTap: () {
                if (inBatchMode) {
                  if (onToggleSelection != null) onToggleSelection!(id);
                  return;
                }
                if (onTap != null) onTap!(item, originalIndex);
              },
              onLongPress: () {
                if (onLongPress != null) onLongPress!(item, originalIndex);
              },
            ),
          );
        },
      ),
    );
  }
}
