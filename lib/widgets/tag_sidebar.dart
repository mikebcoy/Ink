import 'package:flutter/material.dart';

class TagSidebar extends StatelessWidget {
  final List<Map<String, dynamic>> tags;
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onLongPressManage;

  const TagSidebar({
    super.key,
    required this.tags,
    required this.selectedIndex,
    required this.onTap,
    required this.onLongPressManage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          const SizedBox(height: 44),
          Expanded(
            child: ListView.builder(
              itemCount: tags.isEmpty ? 0 : tags.length,
              itemBuilder: (context, index) {
                final tag = tags[index];
                final iconCode = (tag['icon'] is int)
                    ? tag['icon'] as int
                    : int.tryParse(tag['icon']?.toString() ?? '') ?? 0xe88a;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Center(
                    child: GestureDetector(
                      onTap: () => onTap(index),
                      onLongPress: onLongPressManage,
                      child: Builder(
                        builder: (context) {
                          final cs = Theme.of(context).colorScheme;
                          return Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: selectedIndex == index
                                  ? cs.primaryContainer
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selectedIndex == index
                                    ? cs.primary
                                    : Colors.transparent,
                              ),
                            ),
                            child: Icon(
                              IconData(iconCode, fontFamily: 'MaterialIcons'),
                              size: 24,
                              color: cs.primary,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
