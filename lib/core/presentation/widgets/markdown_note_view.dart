import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:rutinitasku/core/widgets/markdown_code_block_builder.dart';

/// Reusable widget for displaying and editing note content with optional Markdown support.
class MarkdownNoteView extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool isMarkdownEnabled;
  final bool isViewMode;

  const MarkdownNoteView({
    super.key,
    required this.controller,
    this.onChanged,
    required this.isMarkdownEnabled,
    required this.isViewMode,
  });

  @override
  Widget build(BuildContext context) {
    if (isViewMode && isMarkdownEnabled) {
      final theme = Theme.of(context);
      final primaryColor = theme.colorScheme.primary;

      return Container(
        color: Colors.white,
        width: double.infinity,
        height: double.infinity,
        child: SelectionArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: MarkdownBody(
              data: controller.text.isEmpty
                  ? '*Catatan kosong.*'
                  : controller.text.replaceAllMapped(RegExp(r'\n{3,}'), (m) {
                      final extra = m.group(0)!.length - 2;
                      return '\n\n${'\u200B\n\n' * extra}';
                    }),
              selectable: false,
              softLineBreak: true,
              builders: {'pre': MarkdownCodeBlockBuilder()},
              styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                p: const TextStyle(
                  fontSize: 14.5,
                  color: Colors.black87,
                  height: 1.55,
                ),
                h1: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                  height: 1.4,
                ),
                h2: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                  height: 1.4,
                ),
                h3: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                  height: 1.4,
                ),
                listBullet: TextStyle(
                  fontSize: 14.5,
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
                code: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: Color(0xFF24292F),
                  backgroundColor: Color(0xFFF3F4F6),
                ),
                codeblockPadding: const EdgeInsets.all(14),
                codeblockDecoration: BoxDecoration(
                  color: const Color(0xFFF6F8FA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFD0D7DE)),
                ),
                blockquotePadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                blockquoteDecoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.06),
                  border: Border(
                    left: BorderSide(color: primaryColor, width: 4),
                  ),
                ),
                horizontalRuleDecoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16.0),
      child: TextField(
        controller: controller,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        readOnly: isViewMode,
        style: TextStyle(
          fontFamily: isMarkdownEnabled && !isViewMode ? 'Courier' : null,
          fontSize: 14,
        ),
        decoration: InputDecoration(
          hintText: isViewMode
              ? null
              : (isMarkdownEnabled
                  ? 'Tulis catatan Anda di sini (Mendukung Markdown)...'
                  : 'Tulis catatan Anda di sini...'),
          border: InputBorder.none,
          hintStyle: TextStyle(color: Colors.grey[400]),
        ),
        onChanged: onChanged,
      ),
    );
  }
}
