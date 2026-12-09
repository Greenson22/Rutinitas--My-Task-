import 'package:flutter/material.dart';

/// Input manual ikon/emoji untuk group dan folder dokumen.
class DocumentEmojiPicker extends StatefulWidget {
  final String selectedEmoji;
  final ValueChanged<String> onSelected;

  const DocumentEmojiPicker({
    super.key,
    required this.selectedEmoji,
    required this.onSelected,
  });

  @override
  State<DocumentEmojiPicker> createState() => _DocumentEmojiPickerState();
}

class _DocumentEmojiPickerState extends State<DocumentEmojiPicker> {
  late final TextEditingController _iconController;

  @override
  void initState() {
    super.initState();
    _iconController = TextEditingController(text: widget.selectedEmoji);
  }

  @override
  void didUpdateWidget(covariant DocumentEmojiPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedEmoji != oldWidget.selectedEmoji &&
        widget.selectedEmoji != _iconController.text) {
      _iconController.text = widget.selectedEmoji;
    }
  }

  @override
  void dispose() {
    _iconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _iconController,
      decoration: const InputDecoration(
        labelText: 'Ikon / Emoji',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: (value) {
        final trimmed = value.trim();
        widget.onSelected(trimmed.isEmpty ? '📁' : trimmed);
      },
    );
  }
}
