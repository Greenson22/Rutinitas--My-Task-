// lib/features/daily/presentation/widgets/checklist_detail/checklist_control_panel.dart

import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/confirm_dialog.dart';
import 'package:rutinitasku/core/presentation/widgets/move_target_picker_dialog.dart';
import 'package:rutinitasku/features/checklist/data/services/checklist_history_storage_service.dart';
import '../../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../data/models/daily_model.dart';

class ChecklistControlPanel extends StatefulWidget {
  final DailySubject subject;
  final TextEditingController singleInputController;
  final VoidCallback onAddRootItem;
  final VoidCallback onPasteFromClipboard;
  final ValueChanged<bool> onDateActiveChanged;
  final ValueChanged<String?> onDateTypeChanged;
  final VoidCallback onSelectStartDate;
  final VoidCallback onSelectEndDate;
  final bool isEditMode;
  final bool isAllSelected;
  final ValueChanged<bool?> onSelectAllChanged;
  final bool isAllFinishedSelected;
  final ValueChanged<bool?> onSelectAllFinishedChanged;
  final VoidCallback onMarkAllDone;
  final bool hideFinishedItems;
  final VoidCallback onToggleHideFinished;

  // === PROPERTI BARU UNTUK FOLDING TREE ===
  final bool defaultCardExpanded;
  final ValueChanged<bool> onDefaultExpandedPrefChanged;
  final Function(bool) onTriggerAllExpansion;

  // === KONTROL SAKELAR BARU: AKSES IMPOR DATA DATA JSON ===
  final VoidCallback onImportJsonPressed;

  // === KONTROL PINDAH SEKSI LAZY-EXPAND ===
  final List<ChecklistSection> availableSections;
  final String currentSectionName;
  final ValueChanged<ChecklistSection>? onMoveToSection;

  // === KONTROL MODE MONITOR & DAILY TRACKER ===
  final ValueChanged<bool>? onToggleMonitorMode;
  final ValueChanged<bool>? onToggleDailyTracker;

  const ChecklistControlPanel({
    super.key,
    required this.subject,
    required this.singleInputController,
    required this.onAddRootItem,
    required this.onPasteFromClipboard,
    required this.onDateActiveChanged,
    required this.onDateTypeChanged,
    required this.onSelectStartDate,
    required this.onSelectEndDate,
    required this.isEditMode,
    required this.isAllSelected,
    required this.onSelectAllChanged,
    required this.isAllFinishedSelected,
    required this.onSelectAllFinishedChanged,
    required this.onMarkAllDone,
    required this.hideFinishedItems,
    required this.onToggleHideFinished,
    required this.defaultCardExpanded,
    required this.onDefaultExpandedPrefChanged,
    required this.onTriggerAllExpansion,
    // --- MASUKKAN BARU KE CONSTRUCTOR ---
    required this.onImportJsonPressed,
    this.availableSections = const [],
    this.currentSectionName = '',
    this.onMoveToSection,
    this.onToggleMonitorMode,
    this.onToggleDailyTracker,
  });

  @override
  State<ChecklistControlPanel> createState() => _ChecklistControlPanelState();
}

class _ChecklistControlPanelState extends State<ChecklistControlPanel> {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey.shade50,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Kartu Pengaturan (Mode Monitor, Default Anak Terbuka, Tanggal)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                // Mode Monitor
                Row(
                  children: [
                    Icon(
                      widget.subject.isMonitorMode
                          ? Icons.monitor_heart_rounded
                          : Icons.monitor_heart_outlined,
                      size: 18,
                      color: widget.subject.isMonitorMode
                          ? Colors.indigo
                          : Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Mode Monitor',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: widget.subject.isMonitorMode,
                        activeColor: Colors.indigo,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: widget.onToggleMonitorMode,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 8),
                // Daily Tracker
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 17,
                      color: widget.subject.isDailyTrackerEnabled
                          ? Colors.teal
                          : Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Daily Tracker',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: widget.subject.isDailyTrackerEnabled,
                        activeColor: Colors.teal,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: (val) async {
                          if (!val || widget.subject.linkedHistoryId != null) {
                            widget.onToggleDailyTracker?.call(val);
                            return;
                          }
                          final action = await showDialog<String>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Siapkan File History'),
                              content: const Text(
                                'Daily Tracker membutuhkan file history. Buat file history baru atau pilih yang sudah ada:',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Batal'),
                                ),
                                OutlinedButton(
                                  onPressed: () =>
                                      Navigator.pop(ctx, 'pick'),
                                  child: const Text('Pilih yang Ada'),
                                ),
                                ElevatedButton(
                                  onPressed: () =>
                                      Navigator.pop(ctx, 'create'),
                                  child: const Text('Buat Baru'),
                                ),
                              ],
                            ),
                          );
                          if (action == null || !context.mounted) return;

                          final historyService =
                              ChecklistHistoryStorageService();
                          if (action == 'create') {
                            final nameController = TextEditingController(
                              text: 'History ${widget.subject.subjectName}',
                            );
                            final name = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Buat File History Baru'),
                                content: TextField(
                                  controller: nameController,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                    hintText: 'Nama file history',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Batal'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(
                                      ctx,
                                      nameController.text.trim(),
                                    ),
                                    child: const Text('Buat'),
                                  ),
                                ],
                              ),
                            );
                            if (name != null && name.isNotEmpty) {
                              final newHistory = ChecklistHistoryFile(
                                id: 'hist_${DateTime.now().microsecondsSinceEpoch}',
                                name: name,
                              );
                              await historyService.saveHistory(newHistory);
                              if (mounted) {
                                setState(() {
                                  widget.subject.linkedHistoryId =
                                      newHistory.id;
                                  widget.subject.linkedHistoryName =
                                      newHistory.name;
                                });
                                widget.onToggleDailyTracker?.call(true);
                              }
                            }
                          } else if (action == 'pick') {
                            final allHistories =
                                await historyService.listAllHistories();
                            if (!context.mounted) return;
                            if (allHistories.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Belum ada file history di checklist_histories.',
                                  ),
                                ),
                              );
                              return;
                            }
                            await MoveTargetPickerDialog.showSingleLevel<
                                ChecklistHistoryFile>(
                              context: context,
                              title: 'Pilih File History',
                              subtitleLabel:
                                  'Daftar file di checklist_histories:',
                              themeColor: Colors.teal[700]!,
                              items: allHistories,
                              itemTitle: (h) => h.name,
                              itemSubtitle: (h) =>
                                  '${h.logs.length} hari tercatat',
                              itemIcon: Icons.history_rounded,
                              onSelect: (selected) async {
                                final ok = await ConfirmDialog.show(
                                  context: context,
                                  title: 'Hubungkan File History?',
                                  message:
                                      'Checklist ini akan dihubungkan ke file history "${selected.name}" (${selected.logs.length} hari tercatat).',
                                  confirmText: 'Hubungkan',
                                  themeColor: Colors.amber[700]!,
                                );
                                if (ok && mounted) {
                                  setState(() {
                                    widget.subject.linkedHistoryId =
                                        selected.id;
                                    widget.subject.linkedHistoryName =
                                        selected.name;
                                  });
                                  widget.onToggleDailyTracker?.call(true);
                                }
                              },
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const Divider(height: 8),
                // Default Anak Terbuka & Buka/Tutup Semua
                Row(
                  children: [
                    const Icon(
                      Icons.account_tree_outlined,
                      size: 17,
                      color: Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Anak Terbuka:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: widget.defaultCardExpanded,
                        activeColor: Colors.indigo,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: widget.onDefaultExpandedPrefChanged,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => widget.onTriggerAllExpansion(true),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.unfold_more, size: 14, color: Colors.indigo),
                            SizedBox(width: 2),
                            Text(
                              'Buka',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.indigo,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => widget.onTriggerAllExpansion(false),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.unfold_less, size: 14, color: Colors.blueGrey),
                            SizedBox(width: 2),
                            Text(
                              'Tutup',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.blueGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 8),
                // File History
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        size: 16,
                        color: Colors.blueGrey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'File History: ${widget.subject.linkedHistoryName ?? widget.subject.linkedHistoryId ?? 'Belum ada'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final historyService =
                              ChecklistHistoryStorageService();
                          final allHistories =
                              await historyService.listAllHistories();
                          if (!context.mounted) return;
                          if (allHistories.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Belum ada file history di checklist_histories.',
                                ),
                              ),
                            );
                            return;
                          }
                          await MoveTargetPickerDialog.showSingleLevel<
                              ChecklistHistoryFile>(
                            context: context,
                            title: 'Pilih File History',
                            subtitleLabel:
                                'Daftar file di checklist_histories:',
                            themeColor: Colors.teal[700]!,
                            items: allHistories,
                            itemTitle: (h) => h.name,
                            itemSubtitle: (h) =>
                                '${h.logs.length} hari tercatat',
                            itemIcon: Icons.history_rounded,
                            onSelect: (selected) async {
                              final ok = await ConfirmDialog.show(
                                context: context,
                                title: 'Hubungkan File History?',
                                message:
                                    'Checklist ini akan dihubungkan ke file history "${selected.name}" (${selected.logs.length} hari tercatat).',
                                confirmText: 'Hubungkan',
                                themeColor: Colors.amber[700]!,
                              );
                              if (ok && mounted) {
                                setState(() {
                                  widget.subject.linkedHistoryId = selected.id;
                                  widget.subject.linkedHistoryName =
                                      selected.name;
                                });
                              }
                            },
                          );
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          widget.subject.linkedHistoryId == null
                              ? 'Pilih'
                              : 'Ganti',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.teal,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 10),
                // Aktifkan Tanggal
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Aktifkan Tanggal:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: widget.subject.isDateActive,
                        activeColor: Colors.teal,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: widget.onDateActiveChanged,
                      ),
                    ),
                    if (widget.subject.isDateActive) ...[
                      const Spacer(),
                      PopupMenuButton<String>(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: widget.onDateTypeChanged,
                        itemBuilder: (context) =>
                            AppPopupMenuHelper.buildEntries<String>([
                              AppPopupMenuItemData<String>(
                                value: 'single',
                                label: 'Biasa',
                                icon: Icons.event_outlined,
                                color: widget.subject.dateType == 'single'
                                    ? Colors.teal
                                    : null,
                              ),
                              AppPopupMenuItemData<String>(
                                value: 'range',
                                label: 'Rentang',
                                icon: Icons.date_range_outlined,
                                color: widget.subject.dateType == 'range'
                                    ? Colors.teal
                                    : null,
                              ),
                            ]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.subject.dateType == 'range'
                                    ? 'Rentang'
                                    : 'Biasa',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.arrow_drop_down,
                                size: 18,
                                color: Colors.black54,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (widget.subject.isDateActive)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0, left: 24.0),
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: widget.onSelectStartDate,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            widget.subject.dateType == 'range'
                                ? 'Dari: ${widget.subject.date}'
                                : widget.subject.date ?? 'Pilih Tanggal',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.teal,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.subject.dateType == 'range') ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6.0),
                            child: Text(
                              '—',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onSelectEndDate,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Sampai: ${widget.subject.endDate}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.teal,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),

          if (widget.isEditMode && widget.subject.subMateri.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          activeColor: Colors.teal,
                          value: widget.isAllSelected,
                          onChanged: widget.onSelectAllChanged,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        const Text(
                          'Pilih Semua Item',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Checkbox(
                          activeColor: Colors.green,
                          value: widget.isAllFinishedSelected,
                          onChanged: widget.onSelectAllFinishedChanged,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        const Text(
                          'Pilih Semua Selesai',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 8),

          // 3. Tombol Tandai Semua Selesai & Sembunyikan Selesai
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.subject.subMateri.isEmpty
                      ? null
                      : widget.onMarkAllDone,
                  icon: const Icon(Icons.done_all, size: 15),
                  label: const Text(
                    'Tandai Selesai',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal[700],
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onToggleHideFinished,
                  icon: Icon(
                    widget.hideFinishedItems
                        ? Icons.visibility_off
                        : Icons.visibility,
                    size: 15,
                  ),
                  label: Text(
                    widget.hideFinishedItems
                        ? 'Tampilkan Selesai'
                        : 'Sembunyi Selesai',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.blueGrey[700],
                    side: BorderSide(color: Colors.blueGrey.shade200),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionIcon({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }
}
