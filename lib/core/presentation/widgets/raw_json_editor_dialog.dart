// lib/core/presentation/widgets/raw_json_editor_dialog.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'base_popup_dialog.dart';

/// TextEditingController dengan pewarnaan sintaks JSON secara langsung.
class JsonSyntaxTextEditingController extends TextEditingController {
  JsonSyntaxTextEditingController({super.text});

  static final RegExp _tokenRegex = RegExp(
    r'("(?:\\.|[^"\\])*")\s*:|("(?:\\.|[^"\\])*")|\b(true|false)\b|\b(null)\b|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)|([{}[\]])|([:,])',
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = style ??
        const TextStyle(
          fontFamily: 'monospace',
          fontSize: 13,
          color: Color(0xFFCDD6F4),
        );

    final source = text;
    if (source.isEmpty) {
      return TextSpan(style: baseStyle, text: '');
    }

    final spans = <TextSpan>[];
    int lastEnd = 0;

    for (final match in _tokenRegex.allMatches(source)) {
      if (match.start > lastEnd) {
        spans.add(
          TextSpan(
            text: source.substring(lastEnd, match.start),
            style: baseStyle,
          ),
        );
      }

      final fullMatch = match.group(0)!;
      if (match.group(1) != null) {
        // Key JSON ("key":) -> pisahkan key dan titik dua
        final keyPart = match.group(1)!;
        final rest = fullMatch.substring(keyPart.length);
        spans.add(
          TextSpan(
            text: keyPart,
            style: baseStyle.copyWith(
              color: const Color(0xFF89DCEB),
              fontWeight: FontWeight.w600,
            ),
          ),
        );
        if (rest.isNotEmpty) {
          spans.add(
            TextSpan(
              text: rest,
              style: baseStyle.copyWith(color: const Color(0xFF9399B2)),
            ),
          );
        }
      } else if (match.group(2) != null) {
        // String value
        spans.add(
          TextSpan(
            text: fullMatch,
            style: baseStyle.copyWith(color: const Color(0xFFA6E3A1)),
          ),
        );
      } else if (match.group(3) != null) {
        // Boolean
        spans.add(
          TextSpan(
            text: fullMatch,
            style: baseStyle.copyWith(
              color: const Color(0xFFCBA6F7),
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      } else if (match.group(4) != null) {
        // null
        spans.add(
          TextSpan(
            text: fullMatch,
            style: baseStyle.copyWith(
              color: const Color(0xFFF38BA8),
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if (match.group(5) != null) {
        // Number
        spans.add(
          TextSpan(
            text: fullMatch,
            style: baseStyle.copyWith(color: const Color(0xFFFAB387)),
          ),
        );
      } else if (match.group(6) != null) {
        // Braces & Brackets
        spans.add(
          TextSpan(
            text: fullMatch,
            style: baseStyle.copyWith(
              color: const Color(0xFFF9E2AF),
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      } else if (match.group(7) != null) {
        // Colon & Comma
        spans.add(
          TextSpan(
            text: fullMatch,
            style: baseStyle.copyWith(color: const Color(0xFF9399B2)),
          ),
        );
      }

      lastEnd = match.end;
    }

    if (lastEnd < source.length) {
      spans.add(
        TextSpan(text: source.substring(lastEnd), style: baseStyle),
      );
    }

    return TextSpan(style: baseStyle, children: spans);
  }
}

/// Dialog reusable untuk melihat dan mengedit Raw JSON dengan syntax highlighting,
/// validasi langsung, dan tombol format otomatis.
class RawJsonEditorDialog extends StatefulWidget {
  final String initialJson;
  final String title;
  final Color themeColor;
  final Color titleColor;

  const RawJsonEditorDialog({
    super.key,
    required this.initialJson,
    this.title = 'Edit Raw JSON',
    this.themeColor = Colors.teal,
    this.titleColor = Colors.white,
  });

  /// Menampilkan dialog editor Raw JSON dan mengembalikan string JSON valid
  /// hasil editan, atau `null` jika dibatalkan.
  static Future<String?> show(
    BuildContext context, {
    required String initialJson,
    String title = 'Edit Raw JSON',
    Color themeColor = Colors.teal,
    Color titleColor = Colors.white,
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) => RawJsonEditorDialog(
        initialJson: initialJson,
        title: title,
        themeColor: themeColor,
        titleColor: titleColor,
      ),
    );
  }

  @override
  State<RawJsonEditorDialog> createState() => _RawJsonEditorDialogState();
}

class _RawJsonEditorDialogState extends State<RawJsonEditorDialog> {
  late final JsonSyntaxTextEditingController _controller;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _verticalScrollController = ScrollController();
  final FocusNode _editorFocusNode = FocusNode();

  String? _errorMessage;
  bool _isSearchVisible = false;
  List<int> _matchOffsets = [];
  int _currentMatchIndex = -1;

  @override
  void initState() {
    super.initState();
    _controller = JsonSyntaxTextEditingController(
      text: _tryPrettyPrint(widget.initialJson) ?? widget.initialJson,
    );
    _validateJson(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchController.dispose();
    _verticalScrollController.dispose();
    _editorFocusNode.dispose();
    super.dispose();
  }

  String? _tryPrettyPrint(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return null;
    }
  }

  void _validateJson(String value) {
    try {
      jsonDecode(value);
      if (_errorMessage != null) {
        setState(() => _errorMessage = null);
      }
    } on FormatException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    }
  }

  void _handleFormat() {
    final formatted = _tryPrettyPrint(_controller.text);
    if (formatted != null) {
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      _validateJson(formatted);
    }
  }

  void _performSearch(String query, {bool resetIndex = true}) {
    final trimmed = query.toLowerCase();
    if (trimmed.isEmpty) {
      setState(() {
        _matchOffsets = [];
        _currentMatchIndex = -1;
      });
      return;
    }

    final textLower = _controller.text.toLowerCase();
    final offsets = <int>[];
    int start = 0;
    while (true) {
      final idx = textLower.indexOf(trimmed, start);
      if (idx == -1) break;
      offsets.add(idx);
      start = idx + trimmed.length;
    }

    setState(() {
      _matchOffsets = offsets;
      if (offsets.isEmpty) {
        _currentMatchIndex = -1;
      } else if (resetIndex || _currentMatchIndex >= offsets.length) {
        _currentMatchIndex = 0;
      }
    });

    if (offsets.isNotEmpty) {
      _jumpToMatch(_currentMatchIndex, requestEditorFocus: false);
    }
  }

  void _jumpToMatch(int index, {bool requestEditorFocus = true}) {
    if (index < 0 || index >= _matchOffsets.length) return;
    final offset = _matchOffsets[index];
    final queryLen = _searchController.text.length;

    if (requestEditorFocus) {
      _editorFocusNode.requestFocus();
    }
    _controller.selection = TextSelection(
      baseOffset: offset,
      extentOffset: offset + queryLen,
    );

    if (_verticalScrollController.hasClients) {
      final lineIndex = _controller.text.substring(0, offset).split('\n').length - 1;
      const lineHeight = 13.0 * 1.45;
      final targetOffset = (lineIndex * lineHeight - 60).clamp(
        0.0,
        _verticalScrollController.position.maxScrollExtent,
      );
      _verticalScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  void _nextMatch() {
    if (_matchOffsets.isEmpty) return;
    setState(() {
      _currentMatchIndex = (_currentMatchIndex + 1) % _matchOffsets.length;
    });
    _jumpToMatch(_currentMatchIndex);
  }

  void _prevMatch() {
    if (_matchOffsets.isEmpty) return;
    setState(() {
      _currentMatchIndex =
          (_currentMatchIndex - 1 + _matchOffsets.length) % _matchOffsets.length;
    });
    _jumpToMatch(_currentMatchIndex);
  }

  Future<void> _handleCopy() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('JSON disalin ke clipboard'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isValid = _errorMessage == null;

    return BasePopupDialog(
      themeColor: widget.themeColor,
      titleColor: widget.titleColor,
      title: Row(
        children: [
          Icon(Icons.data_object_rounded, color: widget.titleColor, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: TextStyle(
                color: widget.titleColor,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            key: const Key('btn_search_raw_json'),
            tooltip: 'Cari teks',
            icon: Icon(
              _isSearchVisible ? Icons.search_off_rounded : Icons.search_rounded,
              color: widget.titleColor,
              size: 20,
            ),
            onPressed: () {
              setState(() {
                _isSearchVisible = !_isSearchVisible;
                if (!_isSearchVisible) {
                  _searchController.clear();
                  _matchOffsets = [];
                  _currentMatchIndex = -1;
                }
              });
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          IconButton(
            key: const Key('btn_format_raw_json'),
            tooltip: 'Rapikan JSON',
            icon: Icon(Icons.auto_fix_high_rounded, color: widget.titleColor, size: 20),
            onPressed: isValid ? _handleFormat : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          IconButton(
            key: const Key('btn_copy_raw_json'),
            tooltip: 'Salin JSON',
            icon: Icon(Icons.copy_rounded, color: widget.titleColor, size: 20),
            onPressed: _handleCopy,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
      content: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status validasi JSON
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isValid
                    ? Colors.green.withValues(alpha: 0.12)
                    : Colors.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isValid
                      ? Colors.green.withValues(alpha: 0.4)
                      : Colors.red.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isValid ? Icons.check_circle_rounded : Icons.error_rounded,
                    size: 16,
                    color: isValid ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isValid ? 'JSON Valid' : 'Format JSON tidak valid: $_errorMessage',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isValid ? Colors.green.shade800 : Colors.red.shade800,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_isSearchVisible) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, size: 18, color: Colors.blueGrey),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        key: const Key('field_search_raw_json'),
                        controller: _searchController,
                        autofocus: true,
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Cari teks di JSON...',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 6),
                        ),
                        onChanged: (val) => _performSearch(val),
                        onSubmitted: (_) => _nextMatch(),
                      ),
                    ),
                    Text(
                      _matchOffsets.isEmpty
                          ? '0/0'
                          : '${_currentMatchIndex + 1}/${_matchOffsets.length}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
                      tooltip: 'Sebelumnya',
                      onPressed: _matchOffsets.isEmpty ? null : _prevMatch,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                      tooltip: 'Berikutnya',
                      onPressed: _matchOffsets.isEmpty ? null : _nextMatch,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'Tutup pencarian',
                      onPressed: () {
                        setState(() {
                          _isSearchVisible = false;
                          _searchController.clear();
                          _matchOffsets = [];
                          _currentMatchIndex = -1;
                        });
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            // Area editor kode berwarna
            Flexible(
              child: Container(
                constraints: const BoxConstraints(minHeight: 220, maxHeight: 400),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isValid
                        ? const Color(0xFF313244)
                        : Colors.redAccent.withValues(alpha: 0.7),
                  ),
                ),
                child: Scrollbar(
                  controller: _verticalScrollController,
                  child: SingleChildScrollView(
                    controller: _verticalScrollController,
                    padding: const EdgeInsets.all(12),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: IntrinsicWidth(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 280),
                          child: TextField(
                            key: const Key('field_raw_json_editor'),
                            controller: _controller,
                            focusNode: _editorFocusNode,
                            onChanged: _validateJson,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            cursorColor: const Color(0xFF89DCEB),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              height: 1.45,
                              color: Color(0xFFCDD6F4),
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.content_paste_rounded, size: 17),
              label: const Text('Tempel'),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text;
                if (text != null && text.isNotEmpty && mounted) {
                  setState(() {
                    _controller.text = text;
                  });
                }
              },
            ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              key: const Key('btn_save_raw_json'),
              onPressed: isValid ? () => Navigator.pop(context, _controller.text) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeColor,
              ),
              child: Text('Simpan', style: TextStyle(color: widget.titleColor)),
            ),
          ],
        ),
      ),
    );
  }
}
