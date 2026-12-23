import 'package:flutter/material.dart';
import '../filereadf.dart';

class EntryCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final bool inBatchMode;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool?>? onCheckboxChanged;

  const EntryCard({
    super.key,
    required this.entry,
    this.inBatchMode = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.onCheckboxChanged,
  });

  @override
  Widget build(BuildContext context) {
    final title = entry['title']?.toString() ?? '(无标题)';
    final time = entry['time']?.toString() ?? '';
    final place = entry['place']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          if (inBatchMode)
            Theme(
              data: Theme.of(context).copyWith(
                checkboxTheme: CheckboxThemeData(
                  fillColor: WidgetStateProperty.resolveWith(
                    (states) => Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              child: Checkbox(value: selected, onChanged: onCheckboxChanged),
            ),
          Expanded(
            child: Card(
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        [
                          formatIsoForDisplay(time),
                          place,
                        ].where((s) => s.isNotEmpty).join(' · '),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
