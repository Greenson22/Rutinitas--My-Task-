import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/presentation/widgets/app_bottom_sheet_menu.dart';
import '../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../../core/presentation/widgets/base_popup_dialog.dart';

class QuizPasswordResult {
  final String password;
  final bool remember;

  const QuizPasswordResult({
    required this.password,
    this.remember = false,
  });
}

class QuizPasswordDialog extends StatefulWidget {
  final String title;
  final String fileName;
  final String confirmLabel;
  final bool showRememberCheckbox;
  final Future<bool> Function(String password)? onVerifyPassword;
  final Color headerColor;

  const QuizPasswordDialog({
    super.key,
    required this.title,
    required this.fileName,
    this.confirmLabel = 'Buka',
    this.showRememberCheckbox = false,
    this.onVerifyPassword,
    this.headerColor = Colors.amber,
  });

  static Future<QuizPasswordResult?> show(
    BuildContext context, {
    required String title,
    required String fileName,
    String confirmLabel = 'Buka',
    bool showRememberCheckbox = false,
    Future<bool> Function(String password)? onVerifyPassword,
    Color headerColor = Colors.amber,
  }) {
    return showDialog<QuizPasswordResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => QuizPasswordDialog(
        title: title,
        fileName: fileName,
        confirmLabel: confirmLabel,
        showRememberCheckbox: showRememberCheckbox,
        onVerifyPassword: onVerifyPassword,
        headerColor: headerColor,
      ),
    );
  }

  @override
  State<QuizPasswordDialog> createState() => _QuizPasswordDialogState();
}

class _QuizPasswordDialogState extends State<QuizPasswordDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _obscureText = true; // Default sembunyi
  bool _rememberPassword = false; // Default tidak disimpan
  bool _isVerifying = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pwd = _controller.text;
    if (pwd.isEmpty) {
      setState(() => _errorText = 'Password tidak boleh kosong.');
      return;
    }

    if (widget.onVerifyPassword != null) {
      setState(() {
        _isVerifying = true;
        _errorText = null;
      });
      final isValid = await widget.onVerifyPassword!(pwd);
      if (!mounted) return;
      if (!isValid) {
        setState(() {
          _isVerifying = false;
          _errorText = 'Password salah! Gagal mendekripsi file.';
        });
        return;
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      QuizPasswordResult(
        password: pwd,
        remember: _rememberPassword,
      ),
    );
  }

  Future<void> _showQrOptions() async {
    final choice = await AppBottomSheetMenu.show<String>(
      context,
      title: 'Buka dengan QR Code',
      items: [
        AppPopupMenuItemData<String>(
          value: 'camera',
          label: 'Scan QR Code dengan Kamera',
          icon: Icons.camera_alt_outlined,
          color: Colors.indigo,
        ),
        AppPopupMenuItemData<String>(
          value: 'image',
          label: 'Pilih Gambar QR Code',
          icon: Icons.image_outlined,
          color: Colors.teal,
        ),
      ],
    );
    if (!mounted || choice == null) return;
    if (choice == 'camera') {
      await _scanFromCamera();
    } else if (choice == 'image') {
      await _scanFromImage();
    }
  }

  Future<void> _scanFromCamera() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => _QuizQrScannerPage(),
      ),
    );
    if (!mounted || scanned == null || scanned.isEmpty) return;
    _controller.text = scanned;
    await _submit();
  }

  Future<void> _scanFromImage() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    if (!mounted || result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null || path.isEmpty) return;

    final controller = MobileScannerController();
    try {
      final capture = await controller.analyzeImage(path);
      final code = capture?.barcodes.firstOrNull?.rawValue;
      if (!mounted) return;
      if (code == null || code.isEmpty) {
        setState(() {
          _errorText = 'QR Code tidak ditemukan pada gambar.';
        });
        return;
      }
      _controller.text = code;
      await _submit();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Gagal membaca QR Code dari gambar.';
      });
    } finally {
      await controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BasePopupDialog(
      themeColor: widget.headerColor,
      titleColor: Colors.white,
      title: Row(
        children: [
          const Icon(Icons.lock_outline, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'File: ${widget.fileName}',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.amber.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.enhanced_encryption_outlined,
                  size: 16,
                  color: Colors.amber.shade800,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Algoritma Kunci: AES-256 (GCM)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            obscureText: _obscureText,
            autofocus: true,
            enabled: !_isVerifying,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Masukkan password...',
              errorText: _errorText,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.key_outlined),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Scan QR Code',
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: _isVerifying ? null : _showQrOptions,
                  ),
                  IconButton(
                    tooltip: _obscureText
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    icon: Icon(
                      _obscureText ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureText = !_obscureText;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          if (widget.showRememberCheckbox) ...[
            const SizedBox(height: 6),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              title: const Text(
                'Ingat password',
                style: TextStyle(fontSize: 13),
              ),
              value: _rememberPassword,
              onChanged: _isVerifying
                  ? null
                  : (val) {
                      setState(() {
                        _rememberPassword = val ?? false;
                      });
                    },
            ),
          ],
        ],
      ),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: _isVerifying ? null : () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: _isVerifying ? null : _submit,
            icon: _isVerifying
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.lock_open, size: 18),
            label: Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}

class _QuizQrScannerPage extends StatefulWidget {
  @override
  State<_QuizQrScannerPage> createState() => _QuizQrScannerPageState();
}

class _QuizQrScannerPageState extends State<_QuizQrScannerPage> {
  bool _hasPopped = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code Password'),
      ),
      body: MobileScanner(
        onDetect: (capture) {
          if (_hasPopped) return;
          final code = capture.barcodes.firstOrNull?.rawValue;
          if (code != null && code.isNotEmpty) {
            _hasPopped = true;
            Navigator.of(context).pop(code);
          }
        },
      ),
    );
  }
}
