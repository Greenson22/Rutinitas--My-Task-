import 'package:flutter/material.dart';

class InteractiveSectionHeader extends StatelessWidget {
  final String sectionName;
  final Color themeColor;
  final bool isEditMode;
  final bool isFirst;
  final bool isLast;
  final bool isUpperCase;

  // Aksi
  final VoidCallback onToggleEdit;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onEditName;
  final VoidCallback onDelete;
  final VoidCallback onAddItem;
  final VoidCallback? onToggleVisibility;
  final bool? isHidden;
  final VoidCallback? onToggleCollapse;
  final bool? isCollapsed;
  final int? itemCount;

  const InteractiveSectionHeader({
    super.key,
    required this.sectionName,
    required this.themeColor,
    required this.isEditMode,
    this.isUpperCase = true,
    required this.isFirst,
    required this.isLast,
    required this.onToggleEdit,
    this.onMoveUp,
    this.onMoveDown,
    required this.onEditName,
    required this.onDelete,
    required this.onAddItem,
    this.onToggleVisibility,
    this.isHidden,
    this.onToggleCollapse,
    this.isCollapsed,
    this.itemCount,
  });

  @override
  Widget build(BuildContext context) {
    final String displayedTitle = isUpperCase
        ? sectionName.toUpperCase()
        : sectionName;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        splashColor: themeColor.withOpacity(0.1),
        highlightColor: themeColor.withOpacity(0.05),
        onLongPress: onToggleEdit,
        onTap: onToggleCollapse,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: isEditMode
              ? const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0)
              : const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (onToggleCollapse != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6.0),
                      child: Icon(
                        isCollapsed == true
                            ? Icons.chevron_right
                            : Icons.expand_more,
                        size: 20,
                        color: themeColor,
                      ),
                    ),
                  Flexible(
                    child: Text(
                      displayedTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isHidden == true
                            ? themeColor.withValues(alpha: 0.5)
                            : themeColor,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  if (itemCount != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: themeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$itemCount',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isHidden == true
                              ? themeColor.withValues(alpha: 0.5)
                              : themeColor,
                        ),
                      ),
                    ),
                  ],
                  if (isHidden == true) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blueGrey.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Tersembunyi',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.blueGrey,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                child: isEditMode
                    ? Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.add_circle_outline,
                                color: themeColor,
                                size: 18,
                              ),
                              tooltip: 'Tambah Materi',
                              onPressed: onAddItem,
                            ),
                            IconButton(
                              icon: Icon(Icons.edit, size: 18, color: themeColor),
                              tooltip: 'Ubah Nama',
                              onPressed: onEditName,
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_upward,
                                size: 18,
                                color: Colors.blueGrey,
                              ),
                              tooltip: 'Pindah Atas',
                              onPressed: isFirst ? null : onMoveUp,
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_downward,
                                size: 18,
                                color: Colors.blueGrey,
                              ),
                              tooltip: 'Pindah Bawah',
                              onPressed: isLast ? null : onMoveDown,
                            ),
                            if (onToggleVisibility != null)
                              IconButton(
                                icon: Icon(
                                  isHidden == true
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  size: 18,
                                  color: isHidden == true
                                      ? Colors.grey
                                      : themeColor,
                                ),
                                tooltip: isHidden == true
                                    ? 'Tampilkan Seksi'
                                    : 'Sembunyikan Seksi',
                                onPressed: onToggleVisibility,
                              ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              tooltip: 'Hapus Seksi',
                              onPressed: onDelete,
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const Divider(height: 2, thickness: 1),
            ],
          ),
        ),
      ),
    );
  }
}
