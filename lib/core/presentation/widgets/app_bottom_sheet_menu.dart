import 'package:flutter/material.dart';
import 'app_popup_menu.dart';

/// Menu pilihan yang tampil dari bawah ke atas (BottomSheet) dengan gaya
/// seragam mengikuti [AppPopupMenuButton] / [AppPopupMenuItemData].
class AppBottomSheetMenu {
  static Future<T?> show<T>(
    BuildContext context, {
    String? title,
    required List<AppPopupMenuItemData<T>> items,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (title != null && title.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Divider(height: 1),
              ],
              for (int i = 0; i < items.length; i++) ...[
                if (items[i].showDividerBefore && i > 0)
                  const Divider(height: 1),
                _buildItemTile(sheetContext, items[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildItemTile<T>(
    BuildContext context,
    AppPopupMenuItemData<T> item,
  ) {
    final effectiveColor =
        item.color ??
        (item.isDestructive ? Colors.redAccent : Colors.blueGrey[700]!);
    return ListTile(
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: effectiveColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Icon(item.icon, size: 18, color: effectiveColor),
      ),
      title: Text(
        item.label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: item.isDestructive ? Colors.redAccent : null,
        ),
      ),
      onTap: () => Navigator.of(context).pop(item.value),
    );
  }
}
