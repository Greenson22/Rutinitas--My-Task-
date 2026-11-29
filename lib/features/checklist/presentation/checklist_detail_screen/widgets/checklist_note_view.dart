// lib/features/daily/presentation/widgets/checklist_detail/checklist_note_view.dart

import 'package:flutter/material.dart';
import 'package:rutinitasku/core/presentation/widgets/markdown_note_view.dart';

class ChecklistNoteView extends StatelessWidget {
  final TextEditingController noteController;
  final Function(String) onChanged;
  final bool isMarkdownEnabled;
  final bool isViewMode;

  const ChecklistNoteView({
    super.key,
    required this.noteController,
    required this.onChanged,
    required this.isMarkdownEnabled,
    required this.isViewMode,
  });

  @override
  Widget build(BuildContext context) {
    return MarkdownNoteView(
      controller: noteController,
      onChanged: onChanged,
      isMarkdownEnabled: isMarkdownEnabled,
      isViewMode: isViewMode,
    );
  }
}
