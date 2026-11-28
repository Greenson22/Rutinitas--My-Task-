import 'package:flutter/material.dart';

/// Data model untuk satu item pada [AppPopupMenuButton] atau [AppPopupMenuHelper].
class AppPopupMenuItemData<T> {
  final T value;
  final String label;
  final IconData icon;
  final Color? color;
  final bool isDestructive;
  final bool showDividerBefore;

  const AppPopupMenuItemData({
    required this.value,
    required this.label,
    required this.icon,
    this.color,
    this.isDestructive = false,
    this.showDividerBefore = false,
  });
}

/// Helper untuk membangun daftar [PopupMenuEntry] dengan gaya seragam.
class AppPopupMenuHelper {
  static List<PopupMenuEntry<T>> buildEntries<T>(
    List<AppPopupMenuItemData<T>> items,
  ) {
    final entries = <PopupMenuEntry<T>>[];
    for (final item in items) {
      if (item.showDividerBefore && entries.isNotEmpty) {
        entries.add(const PopupMenuDivider(height: 1));
      }
      final effectiveColor =
          item.color ?? (item.isDestructive ? Colors.redAccent : null);
      entries.add(
        PopupMenuItem<T>(
          value: item.value,
          child: Row(
            children: [
              Icon(
                item.icon,
                size: 18,
                color: effectiveColor ?? Colors.blueGrey[700],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: item.isDestructive
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: effectiveColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return entries;
  }
}

/// Tombol menu popup standar yang reusable di seluruh aplikasi.
class AppPopupMenuButton<T> extends StatelessWidget {
  final List<AppPopupMenuItemData<T>> items;
  final ValueChanged<T> onSelected;
  final IconData icon;
  final Color? iconColor;
  final double iconSize;
  final String? tooltip;

  const AppPopupMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.icon = Icons.more_vert,
    this.iconColor,
    this.iconSize = 20,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      icon: Icon(icon, color: iconColor ?? Colors.grey[600], size: iconSize),
      tooltip: tooltip,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 4,
      onSelected: onSelected,
      itemBuilder: (_) => AppPopupMenuHelper.buildEntries(items),
    );
  }
}
