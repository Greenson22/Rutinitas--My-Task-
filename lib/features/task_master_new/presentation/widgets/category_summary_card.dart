import 'package:flutter/material.dart';

import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../domain/entities/category.dart';
import '../../domain/operations/dashboard_summary.dart';
import 'category_card.dart' show CategoryAction;

/// Kartu kategori ringkas pada dashboard.
///
/// Menampilkan ikon, nama, jumlah tugas aktif, dan ringkasan progres hari ini.
/// Detail tugas dibuka melalui halaman kategori agar dashboard tetap fokus.
class CategorySummaryCard extends StatelessWidget {
  const CategorySummaryCard({
    super.key,
    required this.category,
    required this.todayKey,
    required this.onAction,
    required this.onOpen,
    this.dragHandle,
  });

  final Category category;
  final String todayKey;
  final void Function(CategoryAction action) onAction;
  final VoidCallback onOpen;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final activeTasks = categoryActiveTaskCount(category);
    final targetTasks = categoryTargetTaskCount(category);
    final completedTargets = categoryCompletedTargetCount(category, todayKey);
    final activeToday = categoryActiveTodayCount(category, todayKey);

    return Opacity(
      opacity: category.isHidden ? 0.62 : 1,
      child: Card(
        key: Key('categoryCard_${category.id}'),
        color: category.isHidden ? Colors.grey[100] : null,
        elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (dragHandle != null) ...[
                    dragHandle!,
                    const SizedBox(width: 4),
                  ],
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: category.isHidden
                          ? Colors.grey.withValues(alpha: 0.16)
                          : Colors.indigo.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      category.icon,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              category.name,
                              key: Key('manageTasks_${category.id}'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (category.isHidden) const _HiddenBadge(),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$activeTasks tugas aktif • $activeToday aktif hari ini',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blueGrey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppPopupMenuButton<CategoryAction>(
                    key: Key('categoryMenu_${category.id}'),
                    tooltip: 'Aksi kategori',
                    onSelected: onAction,
                    items: [
                      const AppPopupMenuItemData<CategoryAction>(
                        value: CategoryAction.edit,
                        label: 'Ubah',
                        icon: Icons.edit_outlined,
                      ),
                      AppPopupMenuItemData<CategoryAction>(
                        value: CategoryAction.toggleHidden,
                        label: category.isHidden ? 'Tampilkan' : 'Sembunyikan',
                        icon: category.isHidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      const AppPopupMenuItemData<CategoryAction>(
                        value: CategoryAction.delete,
                        label: 'Hapus',
                        icon: Icons.delete_outline,
                        isDestructive: true,
                        showDividerBefore: true,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      targetTasks == 0
                          ? 'Belum ada target hari ini'
                          : 'Hari ini $completedTargets / $targetTasks target',
                      key: Key('categoryProgress_${category.id}'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.blueGrey[700],
                      ),
                    ),
                  ),
                  Text(
                    'Kelola tugas ›',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.indigo[600],
                    ),
                  ),
                ],
              ),
              if (targetTasks > 0) ...[
                const SizedBox(height: 7),
                Semantics(
                  label:
                      'Progres target ${category.name}: '
                      '$completedTargets dari $targetTasks',
                  value:
                      '${((completedTargets / targetTasks) * 100).round()} '
                      'persen',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: completedTargets / targetTasks,
                      minHeight: 6,
                      backgroundColor: Colors.indigo.withValues(alpha: 0.12),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.teal,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _HiddenBadge extends StatelessWidget {
  const _HiddenBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.blueGrey.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_off, size: 11, color: Colors.blueGrey[600]),
          const SizedBox(width: 3),
          Text(
            'Disembunyikan',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.blueGrey[600],
            ),
          ),
        ],
      ),
    );
  }
}
