import 'package:flutter/material.dart';
import 'base_popup_dialog.dart';

/// Dialog pemilih tujuan pemindahan yang reusable.
/// Mendukung mode daftar 1 tingkat (`showSingleLevel`) dan 2 tingkat (`showGrouped`).
class MoveTargetPickerDialog {
  /// Menampilkan dialog pemilih tujuan 1 tingkat (contoh: Pindah ke Seksi).
  static Future<void> showSingleLevel<T>({
    required BuildContext context,
    required String title,
    required String subtitleLabel,
    required Color themeColor,
    required List<T> items,
    required String Function(T item) itemTitle,
    required String Function(T item) itemSubtitle,
    required IconData itemIcon,
    Widget Function(T item)? itemLeadingBuilder,
    IconData trailingIcon = Icons.drive_file_move_rounded,
    required void Function(T item) onSelect,
  }) {
    return showDialog(
      context: context,
      builder: (dialogCtx) => BasePopupDialog(
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        themeColor: themeColor,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitleLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, idx) {
                    final item = items[idx];
                    return _buildOptionCard(
                      title: itemTitle(item),
                      subtitle: itemSubtitle(item),
                      leading: itemLeadingBuilder != null
                          ? itemLeadingBuilder(item)
                          : Icon(itemIcon, color: themeColor, size: 20),
                      trailing: Icon(
                        trailingIcon,
                        color: themeColor,
                        size: 20,
                      ),
                      onTap: () {
                        Navigator.pop(dialogCtx);
                        onSelect(item);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menampilkan dialog pemilih tujuan 2 tingkat: Seksi -> Item (contoh: Pindah ke Grup Lain).
  static Future<void> showGrouped<T>({
    required BuildContext context,
    required String title,
    required Color themeColor,
    required List<T> items,
    required String Function(T item) sectionOf,
    required String Function(T item) itemTitle,
    String Function(T item)? itemSubtitle,
    String Function(T item)? itemIconEmoji,
    String sectionLabel = 'Pilih Seksi:',
    String sectionCountSuffix = 'Grup',
    Widget Function(BuildContext dialogCtx)? bottomActionBuilder,
    required void Function(T item) onSelect,
  }) {
    final sections = items.map(sectionOf).toSet().toList()..sort();
    String? selectedSection;

    return showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final itemsInSection = selectedSection == null
              ? <T>[]
              : items.where((g) => sectionOf(g) == selectedSection).toList();

          return BasePopupDialog(
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            themeColor: themeColor,
            titleColor: Colors.white,
            content: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selectedSection != null) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setDialogState(() => selectedSection = null),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 14,
                              color: themeColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Seksi: $selectedSection',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: themeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    Text(
                      sectionLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Flexible(
                    child: selectedSection == null
                        ? ListView.separated(
                            shrinkWrap: true,
                            itemCount: sections.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final sec = sections[idx];
                              final count = items
                                  .where((g) => sectionOf(g) == sec)
                                  .length;
                              return _buildOptionCard(
                                title: sec,
                                subtitle: '$count $sectionCountSuffix',
                                leading: Icon(
                                  Icons.folder_copy_rounded,
                                  color: themeColor,
                                  size: 20,
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: themeColor,
                                ),
                                onTap: () => setDialogState(
                                  () => selectedSection = sec,
                                ),
                              );
                            },
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: itemsInSection.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final item = itemsInSection[idx];
                              final emoji = itemIconEmoji?.call(item) ?? '';
                              return _buildOptionCard(
                                title: itemTitle(item),
                                subtitle: itemSubtitle?.call(item),
                                leading: emoji.isNotEmpty
                                    ? Text(
                                        emoji,
                                        style: const TextStyle(fontSize: 20),
                                      )
                                    : Icon(
                                        Icons.folder_outlined,
                                        color: themeColor,
                                        size: 20,
                                      ),
                                trailing: Icon(
                                  Icons.drive_file_move_rounded,
                                  color: themeColor,
                                  size: 20,
                                ),
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  onSelect(item);
                                },
                              );
                            },
                          ),
                  ),
                  if (bottomActionBuilder != null) ...[
                    const Divider(height: 16),
                    bottomActionBuilder(dialogCtx),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static Widget _buildOptionCard({
    required String title,
    String? subtitle,
    required Widget leading,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: leading,
        title: Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              )
            : null,
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}
