// lib/features/daily/presentation/widgets/checklist_detail/checklist_dialog/checklist_tree_view.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/app_popup_menu.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/documents/data/services/document_file_service.dart';
import 'package:rutinitasku/features/documents/presentation/controllers/documents_controller.dart';
import 'package:rutinitasku/features/documents/presentation/screens/document_detail_screen.dart';
import 'package:rutinitasku/features/multimedia/services/multimedia_opener_service.dart';
import 'package:rutinitasku/features/my_quiz/presentation/screens/my_quiz_play_screen.dart';
import 'package:rutinitasku/features/my_quiz/presentation/widgets/quiz_target_picker_dialog.dart';
import '../../../data/models/daily_model.dart';
import 'reminder_picker_dialog.dart';
import 'reset_schedule_dialog.dart';
import 'package:rutinitasku/core/services/notification_service.dart';

class ChecklistTreeView extends StatelessWidget {
  final SubSubjectItem item;
  final int depth;
  final bool isEditMode;
  final List<SubSubjectItem> selectedItems;
  final SubSubjectItem? highlightedItem;
  final bool isFirst;
  final bool isLast;
  final Function(SubSubjectItem, bool) onSelectItem;
  final Function(SubSubjectItem, int) onMoveOrder;
  final int? dragIndex;
  final void Function(List<SubSubjectItem> list, int oldIndex, int newIndex)?
      onReorderChildren;
  final Function(SubSubjectItem) onEditName;
  final VoidCallback onLongPressToggle;
  final Function(SubSubjectItem, bool?) onCheckStatusChanged;
  final Function(SubSubjectItem) onTapToggleStatus;
  final Function(SubSubjectItem) onAddChild;
  final Function(SubSubjectItem) onDeleteItem;

  // Callback untuk kustomisasi Progress angka harian (Menerima parameter string tipe)
  final Function(SubSubjectItem, String)? onToggleItemType;
  final Function(SubSubjectItem)? onResetScheduleChanged;
  final Function(SubSubjectItem)? onUpdateProgressValue;
  final Map<SubSubjectItem, int>? sessionFilledProgressValues;

  // Callback untuk penangan aktivasi/nonaktivasi manual list
  final Function(SubSubjectItem)? onToggleDisable;

  // Callback untuk sekuens expand/collapse tree
  final Function(SubSubjectItem)? onToggleExpansion;

  // Callback opsional untuk meresolve teks akumulasi eksternal (contoh: "(45/100)")
  final String? Function(SubSubjectItem)? resolveExternalAccumulationText;

  // Callback opsional untuk meresolve persentase penyelesaian Card prasyarat (0-100)
  final int? Function(SubSubjectItem)? resolvePrerequisitePercentage;

  // Label opsional untuk item bayangan pada Mode Monitor
  final String? monitorSourceLabel;

  const ChecklistTreeView({
    super.key,
    required this.item,
    required this.depth,
    required this.isEditMode,
    required this.selectedItems,
    required this.highlightedItem,
    required this.isFirst,
    required this.isLast,
    required this.onSelectItem,
    required this.onMoveOrder,
    this.dragIndex,
    this.onReorderChildren,
    required this.onEditName,
    required this.onLongPressToggle,
    required this.onCheckStatusChanged,
    required this.onTapToggleStatus,
    required this.onAddChild,
    required this.onDeleteItem,
    this.onToggleItemType,
    this.onResetScheduleChanged,
    this.onUpdateProgressValue,
    this.sessionFilledProgressValues,
    this.monitorSourceLabel,
    this.onToggleDisable,
    this.onToggleExpansion,
    this.resolveExternalAccumulationText,
    this.resolvePrerequisitePercentage,
  });

  // Fungsi pembantu untuk memformat angka dengan separator titik ribuan Indonesia
  String _formatNumber(int number) {
    return number.toString().replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  @override
  Widget build(BuildContext context) {
    bool isChecked = item.progress == 'selesai';
    bool isCurrentlySelected = selectedItems.contains(item);
    bool isHighlighted = highlightedItem == item;
    double paddingLeft = (depth * 14.0).clamp(0.0, 48.0);

    // Mengecek apakah item ini dikunci oleh relasi kaitan card eksternal (Prasyarat)
    bool isLinkedAndLocked =
        item.linkedSubjectName != null && item.linkedSubjectName!.isNotEmpty;

    // Mengecek apakah item ini menyumbang/mengaitkan akumulasi nilainya ke Card Checklist lain
    bool hasExternalCardLink =
        item.linkedExternalCardName != null &&
        (item.linkedExternalItemId != null || item.linkedExternalItemName != null);

    final String? externalAccumulationText =
        hasExternalCardLink && resolveExternalAccumulationText != null
            ? resolveExternalAccumulationText!(item)
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(vertical: 1),
          decoration: BoxDecoration(
            color: isHighlighted
                ? Colors.amber.withOpacity(0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          padding: EdgeInsets.fromLTRB(paddingLeft, 2, 4, 2),
          child: Row(
            children: [

              // ====================================================
              if (isEditMode) ...[
                if (dragIndex != null)
                  ReorderableDragStartListener(
                    index: dragIndex!,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 20,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                Checkbox(
                  value: isCurrentlySelected,
                  activeColor: Colors.indigo,
                  onChanged: (bool? checked) =>
                      onSelectItem(item, checked == true),
                ),
                const SizedBox(width: 2),
              ],
              Expanded(
                child: isEditMode
                    ? InkWell(
                        onTap: () => onEditName(item),
                        onLongPress: onLongPressToggle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 8.0,
                            horizontal: 4.0,
                          ),
                          child: Row(
                            children: [
                              if (item.subMateri.isNotEmpty)
                                const Icon(
                                  Icons.account_tree_outlined,
                                  size: 16,
                                  color: Colors.indigo,
                                )
                              else if (item.itemType == 'progress')
                                const Icon(
                                  Icons.bar_chart_rounded,
                                  size: 16,
                                  color: Colors.deepOrange,
                                )
                              else if (item.itemType == 'countdown')
                                const Icon(
                                  Icons.exposure_minus_1_rounded,
                                  size: 16,
                                  color: Colors.deepOrange,
                                ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: RichText(
                                  text: TextSpan(
                                    text: _formatItemTitle(item),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontFamily:
                                          'Roboto', // Memastikan fallback font aman
                                      color: item.isDisabled
                                          ? Colors.red.shade400
                                          : (item.textColor != null
                                                ? Color(item.textColor!)
                                                : Colors.black87),
                                      decoration: item.isDisabled
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                    children: [
                                      if (isLinkedAndLocked)
                                        const WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.middle,
                                          child: Padding(
                                            padding: EdgeInsets.only(left: 4.0),
                                            child: Icon(
                                              Icons.lock_outline,
                                              size: 14,
                                              color: Colors.amber,
                                            ),
                                          ),
                                        ),
                                      if (hasExternalCardLink)
                                        WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.middle,
                                          child: Padding(
                                            padding: const EdgeInsets.only(left: 4.0),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.bolt,
                                                  size: 15,
                                                  color: Colors.amber,
                                                ),
                                                if (externalAccumulationText != null &&
                                                    externalAccumulationText.isNotEmpty) ...[
                                                  const SizedBox(width: 2),
                                                  Text(
                                                    externalAccumulationText,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.indigo,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      // MENAMPILKAN TANGGAL SELESAI DI MODE EDIT BERBASIS TEXTSPAN
                                      if (isChecked &&
                                          item.finishedDate != null &&
                                          item.finishedDate!.isNotEmpty)
                                        TextSpan(
                                          text: ' (${item.finishedDate})',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.normal,
                                            color: Colors.green.shade700,
                                            decoration: TextDecoration
                                                .none, // Supaya tanggal tidak ikut tercoret
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.edit_note,
                                color: Colors.blueGrey,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      )
                    : Row(
                        children: [
                          item.isDisabled
                              ? const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14.0,
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                )
                              : Checkbox(
                                  value: isChecked,
                                  activeColor:
                                      (item.itemType == 'progress' ||
                                          item.itemType == 'countdown')
                                      ? Colors.deepOrange
                                      : (isLinkedAndLocked
                                            ? Colors.amber[700]
                                            : Colors.teal),
                                  onChanged:
                                      (item.itemType == 'progress' ||
                                          item.itemType == 'countdown')
                                      ? (isChecked
                                            ? (bool? checked) =>
                                                  onCheckStatusChanged(
                                                    item,
                                                    checked,
                                                  )
                                            : (item.stepOnCheckboxTap
                                                  ? (bool? checked) =>
                                                        onCheckStatusChanged(
                                                          item,
                                                          checked,
                                                        )
                                                  : null))
                                      : (bool? checked) =>
                                            onCheckStatusChanged(item, checked),
                                ),
                          Expanded(
                            child: InkWell(
                              onTap: item.isDisabled
                                  ? null
                                  : () {
                                      if (item.itemType == 'progress' ||
                                          item.itemType == 'countdown') {
                                        onUpdateProgressValue?.call(item);
                                      } else {
                                        onTapToggleStatus(item);
                                      }
                                    },
                              onLongPress: onLongPressToggle,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isLinkedAndLocked &&
                                        !item.isDisabled) ...[
                                      Tooltip(
                                        message:
                                            'Dikunci kaitan Card: "${item.linkedSubjectName}"',
                                        child: Icon(
                                          Icons.lock_outline,
                                          size: 15,
                                          color: isChecked
                                              ? Colors.grey
                                              : Colors.amber[800],
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          RichText(
                                            text: TextSpan(
                                              text: _formatItemTitle(item),
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontFamily: 'Roboto',
                                            fontStyle:
                                                !item.isExpanded &&
                                                    item.subMateri.isNotEmpty
                                                ? FontStyle.italic
                                                : (item.isDisabled
                                                      ? FontStyle.italic
                                                      : null),
                                            fontWeight:
                                                item.subMateri.isNotEmpty
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            decoration:
                                                item.isDisabled || isChecked
                                                ? TextDecoration.lineThrough
                                                : null,
                                            color: item.isDisabled
                                                ? Colors.red.shade300
                                                : (isLinkedAndLocked &&
                                                          !isChecked
                                                      ? Colors.grey.shade700
                                                      : (isChecked
                                                            ? Colors.grey
                                                            : (item.textColor !=
                                                                      null
                                                                  ? Color(
                                                                      item.textColor!,
                                                                    )
                                                                  : Colors
                                                                        .black87))),
                                          ),
                                          children: [
                                            if (isLinkedAndLocked &&
                                                resolvePrerequisitePercentage
                                                        ?.call(item) !=
                                                    null)
                                              TextSpan(
                                                text:
                                                    ' (${resolvePrerequisitePercentage!.call(item)}%)',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.amber[800],
                                                ),
                                              ),
                                            if (hasExternalCardLink)
                                              WidgetSpan(
                                                alignment:
                                                    PlaceholderAlignment.middle,
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        left: 4.0,
                                                      ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.bolt,
                                                        size: 15,
                                                        color: isChecked
                                                            ? Colors.grey
                                                            : Colors.amber[700],
                                                      ),
                                                      if (externalAccumulationText != null &&
                                                          externalAccumulationText.isNotEmpty) ...[
                                                        const SizedBox(width: 2),
                                                        Text(
                                                          externalAccumulationText,
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.bold,
                                                            color: isChecked
                                                                ? Colors.grey
                                                                : Colors.indigo.shade700,
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            // MENAMPILKAN TANGGAL SELESAI DI MODE NORMAL/PRATINJAU BERBASIS TEXTSPAN
                                            if (isChecked &&
                                                item.finishedDate != null &&
                                                item.finishedDate!.isNotEmpty)
                                              TextSpan(
                                                text: ' (${item.finishedDate})',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.normal,
                                                  color: Colors.green.shade600,
                                                  decoration: TextDecoration
                                                      .none, // Supaya tanggal tidak ikut tercoret
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (item.description != null &&
                                          item.description!.trim().isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2.0,
                                          ),
                                          child: Text(
                                            item.description!.trim(),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: isChecked
                                                  ? Colors.grey.shade500
                                                  : Colors.grey.shade600,
                                              decoration: item.isDisabled
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      if (monitorSourceLabel != null)
                                        Text(
                                          monitorSourceLabel!,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontStyle: FontStyle.italic,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        ],
                                      ),
                                    ),
                                    if (!item.isExpanded &&
                                        item.subMateri.isNotEmpty)
                                      Container(
                                        margin: const EdgeInsets.only(left: 6),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.blueGrey.withOpacity(
                                            0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          '${item.subMateri.length}',
                                          style: const TextStyle(
                                            fontSize: 9,
                                            color: Colors.blueGrey,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if ((item.itemType == 'progress' ||
                                  item.itemType == 'countdown') &&
                              (sessionFilledProgressValues?[item] ?? 0) > 0)
                            Container(
                              margin: const EdgeInsets.only(right: 6.0),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Colors.green.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                item.itemType == 'countdown'
                                    ? '-${sessionFilledProgressValues![item]}'
                                    : '+${sessionFilledProgressValues![item]}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ),
                          if ((item.itemType == 'progress' ||
                                  item.itemType == 'countdown') &&
                              item.subMateri.isEmpty &&
                              !item.isDisabled)
                            Padding(
                              padding: const EdgeInsets.only(right: 4.0),
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  backgroundColor: isChecked
                                      ? Colors.grey[200]
                                      : Colors.deepOrange.withOpacity(0.1),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                icon: Icon(
                                  item.itemType == 'countdown'
                                      ? Icons.remove_circle_outline_rounded
                                      : Icons.add_circle_outline_rounded,
                                  size: 14,
                                  color: isChecked
                                      ? Colors.grey
                                      : Colors.deepOrange,
                                ),
                                label: Text(
                                  '${_formatNumber(item.currentValue)} / ${_formatNumber(item.targetValue)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isChecked
                                        ? Colors.grey
                                        : Colors.deepOrange[800],
                                  ),
                                ),
                                onPressed: () =>
                                    onUpdateProgressValue?.call(item),
                              ),
                            ),
                        ],
                      ),
              ),
              if (isEditMode) ...[
                AppPopupMenuButton<String>(
                  iconColor: Colors.blueGrey,
                  items: [
                    if (item.hasLinkedDocument)
                      const AppPopupMenuItemData<String>(
                        value: 'open_linked_file',
                        label: 'Buka Berkas',
                        icon: Icons.open_in_new,
                        color: Colors.indigo,
                      ),
                    if (item.hasLinkedQuiz)
                      const AppPopupMenuItemData<String>(
                        value: 'open_linked_quiz',
                        label: 'Buka Kuis',
                        icon: Icons.quiz_outlined,
                        color: Colors.indigo,
                      ),
                    const AppPopupMenuItemData<String>(
                      value: 'add_child',
                      label: 'Tambah Anak',
                      icon: Icons.add_circle_outline,
                      color: Colors.teal,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'toggle_disable',
                      label: item.isDisabled
                          ? 'Aktifkan Kembali'
                          : 'Nonaktifkan List',
                      icon: item.isDisabled
                          ? Icons.check_circle_outline
                          : Icons.block_flipped,
                      color: item.isDisabled ? Colors.green : Colors.red,
                    ),
                    if (item.subMateri.isEmpty && !item.isDisabled) ...[
                      if (item.itemType != 'normal')
                        const AppPopupMenuItemData<String>(
                          value: 'type_normal',
                          label: 'Ubah ke Tipe Normal',
                          icon: Icons.toggle_off_outlined,
                          color: Colors.grey,
                        ),
                      if (item.itemType != 'progress')
                        const AppPopupMenuItemData<String>(
                          value: 'type_progress',
                          label: 'Ubah ke Tipe Progress',
                          icon: Icons.toggle_on_rounded,
                          color: Colors.deepOrange,
                        ),
                      if (item.itemType != 'countdown')
                        const AppPopupMenuItemData<String>(
                          value: 'type_countdown',
                          label: 'Ubah ke Tipe Hitung Mundur',
                          icon: Icons.exposure_minus_1_rounded,
                          color: Colors.deepOrange,
                        ),
                    ],
                    AppPopupMenuItemData<String>(
                      value: 'reset_schedule',
                      label: (item.resetTypeByDay != null &&
                              item.resetTypeByDay!.isNotEmpty)
                          ? 'Jadwal Reset (${item.resetTypeByDay!.length} hari)'
                          : 'Jadwal Tipe Saat Reset',
                      icon: Icons.event_repeat_rounded,
                      color: Colors.teal,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'set_reminder',
                      label: item.reminderDateTime != null
                          ? 'Ubah Pengingat'
                          : 'Atur Pengingat',
                      icon: item.reminderDateTime != null
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      color: Colors.indigo,
                    ),
                    AppPopupMenuItemData<String>(
                      value: 'delete',
                      label: monitorSourceLabel != null
                          ? 'Lepas Item'
                          : 'Hapus Item',
                      icon: monitorSourceLabel != null
                          ? Icons.link_off_rounded
                          : Icons.delete_outline,
                      isDestructive: true,
                      showDividerBefore: true,
                    ),
                  ],
                  onSelected: (String value) async {
                    if (value == 'open_linked_quiz') {
                      final quiz = await QuizTargetPickerDialog.findLinkedQuiz(
                        quizId: item.linkedQuizId!,
                        groupId: item.linkedQuizGroupId,
                        folderId: item.linkedQuizFolderId,
                      );
                      if (!context.mounted) return;
                      if (quiz == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'File kuis tidak ditemukan atau telah dihapus.',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MyQuizPlayScreen(quizItem: quiz),
                        ),
                      );
                      return;
                    }
                    if (value == 'open_linked_file') {
                      final baseDir = await StorageService().getBaseDirSetting();
                      final file = DocumentFileService(baseDir: baseDir)
                          .resolveRelativePath(
                            item.linkedDocumentGroupId!,
                            item.linkedDocumentRelativePath!,
                          );
                      final dir = Directory(file.path);
                      if (await dir.exists()) {
                        final docController = DocumentsController();
                        await docController.loadGroupsData();
                        final targetGroup = docController.allGroupRaw
                            .where((g) => g.id == item.linkedDocumentGroupId)
                            .firstOrNull;
                        if (targetGroup != null && context.mounted) {
                          final targetFolder = targetGroup.folders
                              .where(
                                (f) =>
                                    docController.folderRelativePath(
                                      targetGroup,
                                      f.id,
                                    ) ==
                                    item.linkedDocumentRelativePath,
                              )
                              .firstOrNull;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DocumentDetailScreen(
                                group: targetGroup,
                                baseDir: baseDir,
                                initialFolderId: targetFolder?.id,
                              ),
                            ),
                          );
                        }
                      } else if (await file.exists()) {
                        if (context.mounted) {
                          await MultimediaOpenerService.openFile(context, file);
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Berkas tidak ditemukan'),
                            action: SnackBarAction(
                              label: 'Lepas',
                              onPressed: () {
                                item.linkedDocumentGroupId = null;
                                item.linkedDocumentRelativePath = null;
                                item.linkedDocumentName = null;
                              },
                            ),
                          ),
                        );
                      }
                    } else if (value == 'add_child') {
                      onAddChild(item);
                    } else if (value == 'toggle_disable') {
                      onToggleDisable?.call(item);
                    } else if (value.startsWith('type_')) {
                      onToggleItemType?.call(
                        item,
                        value.replaceFirst('type_', ''),
                      );
                    } else if (value == 'reset_schedule') {
                      final result = await ResetScheduleDialog.show(
                        context: context,
                        itemName: item.subjectName,
                        initialSchedule: item.resetTypeByDay,
                      );
                      if (result != null) {
                        item.resetTypeByDay = result.isEmpty ? null : result;
                        onResetScheduleChanged?.call(item);
                      }
                    } else if (value == 'set_reminder') {
                      final result = await ReminderPickerDialog.show(
                        context: context,
                        title: item.subjectName,
                        initialReminderIso: item.reminderDateTime,
                      );
                      if (result == null) return;
                      if (result.removed) {
                        item.reminderDateTime = null;
                        await NotificationService.instance
                            .cancelReminder('item_${item.id}');
                        onResetScheduleChanged?.call(item);
                      } else if (result.dateTime != null) {
                        item.reminderDateTime =
                            result.dateTime!.toIso8601String();
                        await NotificationService.instance.scheduleReminder(
                          key: 'item_${item.id}',
                          title: 'Pengingat Checklist',
                          body: item.subjectName,
                          scheduledDateTime: result.dateTime!,
                        );
                        onResetScheduleChanged?.call(item);
                      }
                    } else if (value == 'delete') {
                      onDeleteItem(item);
                    }
                  },
                ),
              ],
              if (!isEditMode && item.subMateri.isNotEmpty)
                SizedBox(
                  width: 28,
                  height: 28,
                  child: IconButton(
                    icon: Icon(
                      item.isExpanded
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_right_rounded,
                      color: Colors.blueGrey,
                      size: 20,
                    ),
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                    onPressed: () => onToggleExpansion?.call(item),
                  ),
                ),
            ],
          ),
        ),
        if (item.subMateri.isNotEmpty && (isEditMode || item.isExpanded))
          isEditMode && onReorderChildren != null
              ? ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: item.subMateri.length,
                  onReorder: (oldIndex, newIndex) =>
                      onReorderChildren!(item.subMateri, oldIndex, newIndex),
                  itemBuilder: (context, index) {
                    final child = item.subMateri[index];
                    return KeyedSubtree(
                      key: ValueKey(child),
                      child: ChecklistTreeView(
                        item: child,
                        depth: depth + 1,
                        isEditMode: isEditMode,
                        selectedItems: selectedItems,
                        highlightedItem: highlightedItem,
                        isFirst: index == 0,
                        isLast: index == item.subMateri.length - 1,
                        onSelectItem: onSelectItem,
                        onMoveOrder: onMoveOrder,
                        dragIndex: index,
                        onReorderChildren: onReorderChildren,
                        onEditName: onEditName,
                        onLongPressToggle: onLongPressToggle,
                        onCheckStatusChanged: onCheckStatusChanged,
                        onTapToggleStatus: onTapToggleStatus,
                        onAddChild: onAddChild,
                        onDeleteItem: onDeleteItem,
                        onToggleItemType: onToggleItemType,
                        onResetScheduleChanged: onResetScheduleChanged,
                        onUpdateProgressValue: onUpdateProgressValue,
                        sessionFilledProgressValues:
                            sessionFilledProgressValues,
                        onToggleDisable: onToggleDisable,
                        onToggleExpansion: onToggleExpansion,
                        resolveExternalAccumulationText:
                            resolveExternalAccumulationText,
                        resolvePrerequisitePercentage:
                            resolvePrerequisitePercentage,
                      ),
                    );
                  },
                )
              : Column(
                  children: List.generate(item.subMateri.length, (index) {
                    final child = item.subMateri[index];
                    return ChecklistTreeView(
                      item: child,
                      depth: depth + 1,
                      isEditMode: isEditMode,
                      selectedItems: selectedItems,
                      highlightedItem: highlightedItem,
                      isFirst: index == 0,
                      isLast: index == item.subMateri.length - 1,
                      onSelectItem: onSelectItem,
                      onMoveOrder: onMoveOrder,
                      onEditName: onEditName,
                      onLongPressToggle: onLongPressToggle,
                      onCheckStatusChanged: onCheckStatusChanged,
                      onTapToggleStatus: onTapToggleStatus,
                      onAddChild: onAddChild,
                      onDeleteItem: onDeleteItem,
                      onToggleItemType: onToggleItemType,
                      onUpdateProgressValue: onUpdateProgressValue,
                      sessionFilledProgressValues: sessionFilledProgressValues,
                      onToggleDisable: onToggleDisable,
                      onToggleExpansion: onToggleExpansion,
                      resolveExternalAccumulationText:
                          resolveExternalAccumulationText,
                      resolvePrerequisitePercentage:
                          resolvePrerequisitePercentage,
                    );
                  }),
                ),
      ],
    );
  }

  String _formatItemTitle(SubSubjectItem item) {
    final suffixes = <String>[
      if (item.hasLinkedDocument) '📎',
      if (item.hasLinkedQuiz) '🧩',
    ];
    if (suffixes.isEmpty) return item.subjectName;
    return '${item.subjectName} ${suffixes.join(' ')}';
  }
}
