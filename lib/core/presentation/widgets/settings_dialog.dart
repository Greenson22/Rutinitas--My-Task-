// lib/core/presentation/widgets/settings_dialog.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'base_popup_dialog.dart';
import 'confirm_dialog.dart';
import '../../services/assistive_ball_service.dart';
import 'package:rutinitasku/core/services/quote_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rutinitasku/core/config/task_master_rollout.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/multimedia/services/multimedia_opener_service.dart';
import 'package:rutinitasku/features/myserver/presentation/screens/my_server_screen.dart';
import 'package:rutinitasku/features/data_center/presentation/data_center_screen.dart';

class SettingsDialog extends StatefulWidget {
  final String currentBaseDir;
  final Function(String) onSave;
  final VoidCallback onEncryptionToggled;

  const SettingsDialog({
    super.key,
    required this.currentBaseDir,
    required this.onSave,
    required this.onEncryptionToggled,
  });

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late String _tempSelection;
  bool _isEncryptionEnabled = false;
  bool _rememberPassword = false;
  bool _enableRandomGenerator = false; // Flag untuk status Random Generator
  bool _enableAdBannerShowcase = false; // Flag untuk status Ad Banner Showcase
  bool _enableMyQuiz = false; // Flag untuk status MyQuiz
  final QuoteService _quoteService = QuoteService();
  bool _useDefaultQuotes = true;
  List<QuoteItem> _customQuotes = [];
  bool _useNewTaskMaster = false; // Flag untuk Task Master New
  bool _showAdNoticeOnStartup = true; // Flag untuk dialog info iklan saat buka aplikasi

  // Settings Tampilan Checklist
  bool _sectionDefaultCollapsed = false;
  bool _checklistGroupsDefaultCollapsed = false;
  bool _sectionRememberCollapseState = true;

  // Settings Tampilan Sections (Notes, Prompt, Dokumen)
  bool _sectionsDefaultCollapsed = false;
  bool _sectionsRememberCollapseState = true;

  // Settings Pembukaan File Multimedia (Internal Dialog vs External App)
  bool _openImageInternal = true;
  bool _openAudioInternal = true;
  bool _openPdfInternal = true;

  final StorageService _storageService = StorageService();

  @override
  void initState() {
    super.initState();
    _tempSelection = widget.currentBaseDir;
    _loadEncryptionSettings();
  }

  Future<void> _loadEncryptionSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final useNewModule = await getTaskMasterUseNewModule(useCache: false);
    final useDefaultQuotes = await _quoteService.isDefaultQuotesEnabled();
    final customQuotes = await _quoteService.getCustomQuotes();
    setState(() {
      _useDefaultQuotes = useDefaultQuotes;
      _customQuotes = customQuotes;
      _isEncryptionEnabled = prefs.getBool('is_encrypted') ?? false;
      _rememberPassword = prefs.getBool('remember_password') ?? false;
      // Membaca status fitur eksperimental, defaultnya false
      _enableRandomGenerator =
          prefs.getBool('enable_random_generator') ?? false;
      _enableAdBannerShowcase =
          prefs.getBool('enable_ad_banner_showcase') ?? false;
      _enableMyQuiz = prefs.getBool('enable_my_quiz') ?? false;
      _useNewTaskMaster = useNewModule;
      _showAdNoticeOnStartup =
          prefs.getBool('show_ad_notice_on_startup') ?? true;

      // Settings Tampilan Checklist
      _sectionDefaultCollapsed =
          prefs.getBool('section_default_collapsed') ?? false;
      _sectionRememberCollapseState =
          prefs.getBool('section_remember_collapse_state') ?? true;
      _checklistGroupsDefaultCollapsed =
          prefs.getBool('checklist_groups_default_collapsed') ?? false;

      // Settings Tampilan Sections (Notes, Prompt, Dokumen)
      _sectionsDefaultCollapsed =
          prefs.getBool('sections_default_collapsed') ?? false;
      _sectionsRememberCollapseState =
          prefs.getBool('sections_remember_collapse_state') ?? true;

      // Settings Pembukaan File Multimedia
      _openImageInternal =
          prefs.getBool(MultimediaOpenerService.prefOpenImageInternal) ?? true;
      _openAudioInternal =
          prefs.getBool(MultimediaOpenerService.prefOpenAudioInternal) ?? true;
      _openPdfInternal =
          prefs.getBool(MultimediaOpenerService.prefOpenPdfInternal) ?? true;
    });
  }

  Future<void> _pickDirectory() async {
    String? selectedDirectory = await FilePicker.getDirectoryPath();
    if (selectedDirectory != null) {
      setState(() {
        _tempSelection = selectedDirectory;
      });
    }
  }

  Future<void> _handleRememberPasswordToggle(bool value) async {
    if (!value) {
      setState(() {
        _rememberPassword = false;
      });
      await _storageService.setRememberPassword(false);
      return;
    }

    final passwordController = TextEditingController();
    bool obscurePassword = true;

    bool? validated = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Konfirmasi Kata Sandi'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Masukkan kata sandi enkripsi Anda saat ini untuk mengaktifkan fitur "Ingat Kata Sandi".',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi Saat Ini',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                        size: 20,
                      ),
                      onPressed: () {
                        setModalState(() => obscurePassword = !obscurePassword);
                      },
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  final input = passwordController.text.trim();
                  if (input == StorageService.sessionPassword) {
                    Navigator.pop(ctx, true);
                  } else {
                    Navigator.pop(ctx, false);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                child: const Text(
                  'Verifikasi',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (validated == true) {
      setState(() {
        _rememberPassword = true;
      });
      await _storageService.setRememberPassword(
        true,
        currentPassword: StorageService.sessionPassword,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fitur "Ingat Kata Sandi" berhasil diaktifkan.'),
          backgroundColor: Colors.teal,
        ),
      );
    } else {
      setState(() {
        _rememberPassword = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi salah! Gagal mengaktifkan fitur ingat kata sandi.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _handleEncryptionToggle(bool value) async {
    final passwordController = TextEditingController();
    bool obscurePassword = true;

    bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              value
                  ? 'Aktifkan Pengaturan Enkripsi'
                  : 'Matikan Pengaturan Enkripsi',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value
                      ? 'Masukkan kata sandi induk baru yang akan digunakan untuk mengunci berkas data Anda secara otomatis.'
                      : 'Masukkan kata sandi saat ini untuk menonaktifkan sistem enkripsi global dan mendekripsi kembali data berkas.',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                        size: 20,
                      ),
                      onPressed: () {
                        setModalState(() => obscurePassword = !obscurePassword);
                      },
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  final input = passwordController.text.trim();
                  if (input.isNotEmpty) {
                    Navigator.pop(ctx, true);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                child: Text(
                  value ? 'Setel Sandi' : 'Konfirmasi',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      final inputPassword = passwordController.text.trim();

      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(
          child: CircularProgressIndicator(color: Colors.indigo),
        ),
      );

      try {
        await _storageService.migrateFilesEncryption(
          value,
          inputPassword,
          remember: _rememberPassword,
        );

        if (!mounted) return;
        Navigator.pop(context); // Tutup loading spinner

        setState(() {
          _isEncryptionEnabled = value;
          if (!value) _rememberPassword = false;
        });

        widget.onEncryptionToggled();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? 'Seluruh data fitur berhasil dienkripsi secara otomatis!'
                  : 'Sistem otentikasi enkripsi dinonaktifkan. Seluruh data berhasil didekripsi.',
            ),
            backgroundColor: Colors.teal,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        Navigator.pop(context); // Tutup loading spinner
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Proses gagal. Terjadi kesalahan konfigurasi crypto masal.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleRandomGeneratorToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _enableRandomGenerator = value;
    });
    await prefs.setBool('enable_random_generator', value);
  }

  Future<void> _handleAdBannerShowcaseToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _enableAdBannerShowcase = value;
    });
    await prefs.setBool('enable_ad_banner_showcase', value);
  }

  Future<void> _handleMyQuizToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _enableMyQuiz = value;
    });
    await prefs.setBool('enable_my_quiz', value);
  }

  Future<void> _handleTaskMasterNewToggle(bool value) async {
    if (value) {
      // Dialog konfirmasi untuk mengaktifkan
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.science_outlined, color: Colors.deepPurple),
              SizedBox(width: 8),
              Text('Aktifkan Task Master New?'),
            ],
          ),
          content: const Text(
            'Task Master New adalah penulisan ulang modul pelacak kebiasaan yang sedang diuji.\n\n'
            'Fitur ini mencakup dashboard Hari Ini, riwayat sparse, streak harian, '
            'increment satu klik dengan undo, dan performa tinggi.\n\n'
            'Catatan: Fitur ini berstatus eksperimental. Perubahan modul akan berlaku '
            'setelah aplikasi dimulai ulang.',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Aktifkan'),
            ),
          ],
        ),
      );

      if (confirm == true) {
        setState(() {
          _useNewTaskMaster = true;
        });
        await setTaskMasterUseNewModule(true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Task Master New akan aktif setelah aplikasi dimulai ulang.',
            ),
            backgroundColor: Colors.deepPurple,
          ),
        );
      }
    } else {
      // Dialog konfirmasi untuk menonaktifkan
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 8),
              Text('Kembali ke Modul Lama?'),
            ],
          ),
          content: const Text(
            'Perhatian sebelum menonaktifkan Task Master New:\n\n'
            '• Riwayat baru tersimpan dalam file v2; modul lama dapat membacanya '
            'tetapi tidak menampilkannya.\n'
            '• Detail tertentu (seperti riwayat hari ini) bisa tidak sinkron bila '
            'data diubah dari modul lama.\n\n'
            'Perubahan modul akan berlaku setelah aplikasi dimulai ulang.',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange[800],
                foregroundColor: Colors.white,
              ),
              child: const Text('Nonaktifkan'),
            ),
          ],
        ),
      );

      if (confirm == true) {
        setState(() {
          _useNewTaskMaster = false;
        });
        await setTaskMasterUseNewModule(false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Modul lama akan aktif setelah aplikasi dimulai ulang.',
            ),
            backgroundColor: Colors.blueGrey,
          ),
        );
      }
    }
  }

  Future<void> _handleSectionDefaultCollapsedToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('section_default_collapsed', value);
    setState(() {
      _sectionDefaultCollapsed = value;
    });
  }

  Future<void> _handleSectionRememberCollapseStateToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('section_remember_collapse_state', value);
    setState(() {
      _sectionRememberCollapseState = value;
    });
  }

  Future<void> _handleChecklistGroupsDefaultCollapsedToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('checklist_groups_default_collapsed', value);
    setState(() {
      _checklistGroupsDefaultCollapsed = value;
    });
  }

  Future<void> _handleSectionsDefaultCollapsedToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sections_default_collapsed', value);
    setState(() {
      _sectionsDefaultCollapsed = value;
    });
  }

  Future<void> _handleSectionsRememberCollapseStateToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sections_remember_collapse_state', value);
    setState(() {
      _sectionsRememberCollapseState = value;
    });
  }

  Future<void> _handleShowAdNoticeToggle(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_ad_notice_on_startup', value);
    setState(() {
      _showAdNoticeOnStartup = value;
    });
  }

  Widget _buildSectionHeader(IconData icon, String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: color,
                fontSize: 12.5,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    final spaced = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      spaced.add(children[i]);
      if (i < children.length - 1) {
        spaced.add(
          const Divider(
            height: 1,
            thickness: 1,
            indent: 14,
            endIndent: 14,
            color: Color(0xFFF0F2F6),
          ),
        );
      }
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6EAF2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: spaced,
      ),
    );
  }

  Widget _buildSwitchTile({
    Key? switchKey,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
    IconData? icon,
    Color activeColor = Colors.teal,
  }) {
    final isDisabled = onChanged == null;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      dense: true,
      leading: icon == null
          ? null
          : Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (value && !isDisabled ? activeColor : Colors.grey)
                    .withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: value && !isDisabled ? activeColor : Colors.grey[600],
                size: 19,
              ),
            ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: isDisabled ? Colors.black38 : Colors.black87,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          subtitle,
          style: TextStyle(
            fontSize: 11,
            color: isDisabled ? Colors.black26 : Colors.black54,
            height: 1.3,
          ),
        ),
      ),
      trailing: Switch(
        key: switchKey,
        value: value,
        activeThumbColor: activeColor,
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ==================== HEADER ====================
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE8ECF4)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.indigo.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.settings_rounded,
                      color: Colors.indigo,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pengaturan',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          'Penyimpanan, tampilan & fitur aplikasi',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: Colors.grey[600],
                    tooltip: 'Tutup',
                  ),
                ],
              ),
            ),

            // ==================== BODY ====================
            Flexible(
              child: Container(
                color: const Color(0xFFF6F7FB),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Penyimpanan & Keamanan
                      _buildSectionHeader(
                        Icons.folder_special_rounded,
                        'Penyimpanan & Keamanan',
                        Colors.indigo[700]!,
                      ),
                      _buildCard([
                        if (!Platform.isAndroid)
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (Platform.isLinux) ...[
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: _tempSelection.trim().isEmpty
                                          ? Colors.orange.withValues(alpha: 0.08)
                                          : Colors.indigo.withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: _tempSelection.trim().isEmpty
                                            ? Colors.orange.withValues(alpha: 0.35)
                                            : Colors.indigo.withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          _tempSelection.trim().isEmpty
                                              ? Icons.info_outline_rounded
                                              : Icons.folder_rounded,
                                          size: 18,
                                          color: _tempSelection.trim().isEmpty
                                              ? Colors.orange[800]
                                              : Colors.indigo[700],
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _tempSelection.trim().isEmpty
                                                ? 'Belum ada folder kustom yang dipilih. Silakan pilih folder penyimpanan.'
                                                : _tempSelection,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: _tempSelection.trim().isEmpty
                                                  ? Colors.orange[900]
                                                  : Colors.black87,
                                              fontWeight:
                                                  _tempSelection.trim().isEmpty
                                                      ? FontWeight.w500
                                                      : FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                ElevatedButton.icon(
                                  onPressed: _pickDirectory,
                                  icon: const Icon(Icons.folder_open, size: 18),
                                  label: Text(
                                    Platform.isLinux &&
                                            _tempSelection.trim().isNotEmpty
                                        ? 'Ganti Folder Kustom'
                                        : 'Pilih Folder Kustom',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.indigo,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _buildSwitchTile(
                          icon: _isEncryptionEnabled
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                          title: 'Enkripsi Berkas (.json)',
                          subtitle:
                              'Gunakan AES-256 untuk mengamankan data berkas pilihan.',
                          value: _isEncryptionEnabled,
                          onChanged: _handleEncryptionToggle,
                        ),
                        _buildSwitchTile(
                          icon: Icons.memory_rounded,
                          title: 'Ingat Kata Sandi',
                          subtitle:
                              'Jangan tanyakan sandi lagi saat aplikasi dibuka ulang.',
                          value: _rememberPassword,
                          activeColor: Colors.amber[800]!,
                          onChanged: _isEncryptionEnabled
                              ? _handleRememberPasswordToggle
                              : null,
                        ),
                      ]),
                      const SizedBox(height: 16),

                      // 2. Navigasi & Jaringan (Bola Bantuan hanya 1)
                      _buildSectionHeader(
                        Icons.explore_rounded,
                        'Navigasi & Jaringan',
                        Colors.teal[700]!,
                      ),
                      _buildCard([
                        ListenableBuilder(
                          listenable: AssistiveBallService.instance,
                          builder: (context, _) {
                            final service = AssistiveBallService.instance;
                            final enabled = service.isEnabled;
                            const presetIcons = [
                              'bolt',
                              '⚡',
                              '🚀',
                              '⭐',
                              '🧭',
                              '✨',
                              '🎯',
                              '🔮',
                            ];
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildSwitchTile(
                                  switchKey: const Key('switch_assistive_ball'),
                                  icon: Icons.bolt_rounded,
                                  title: 'Bola Bantuan (Teleport Cepat)',
                                  subtitle:
                                      'Tampilkan bola mengambang untuk berpindah halaman secara instan.',
                                  value: enabled,
                                  onChanged: (val) => service.setEnabled(val),
                                ),
                                if (enabled) ...[
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      10,
                                      14,
                                      4,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Ukuran Bola Bantuan',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              '${service.ballSize.round()} px',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.teal[700],
                                              ),
                                            ),
                                          ],
                                        ),
                                        Slider(
                                          value: service.ballSize,
                                          min: 36,
                                          max: 76,
                                          divisions: 8,
                                          activeColor: Colors.teal,
                                          label:
                                              '${service.ballSize.round()} px',
                                          onChanged: (val) =>
                                              service.setBallSize(val),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Ikon / Simbol Bola',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            TextButton.icon(
                                              onPressed: () async {
                                                final ctrl =
                                                    TextEditingController(
                                                      text:
                                                          service.ballIcon ==
                                                              'bolt'
                                                          ? ''
                                                          : service.ballIcon,
                                                    );
                                                final custom = await showDialog<String>(
                                                  context: context,
                                                  builder: (ctx) => BasePopupDialog(
                                                    themeColor: Colors.teal,
                                                    titleColor: Colors.white,
                                                    title: const Row(
                                                      children: [
                                                        Icon(
                                                          Icons.emoji_symbols_rounded,
                                                          color: Colors.white,
                                                          size: 20,
                                                        ),
                                                        SizedBox(width: 8),
                                                        Expanded(
                                                          child: Text(
                                                            'Simbol Kustom Bola',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              color: Colors.white,
                                                              fontSize: 16,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    content: Padding(
                                                      padding: const EdgeInsets.all(16),
                                                      child: TextField(
                                                        controller: ctrl,
                                                        autofocus: true,
                                                        maxLength: 2,
                                                        decoration: const InputDecoration(
                                                          labelText: 'Masukkan Emoji / Simbol',
                                                          hintText: 'Contoh: 💎, 🌀, ★',
                                                          border: OutlineInputBorder(),
                                                        ),
                                                      ),
                                                    ),
                                                    footer: Padding(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 10,
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.end,
                                                        children: [
                                                          TextButton(
                                                            onPressed: () => Navigator.pop(ctx),
                                                            child: const Text('Batal'),
                                                          ),
                                                          const SizedBox(width: 8),
                                                          ElevatedButton(
                                                            style: ElevatedButton.styleFrom(
                                                              backgroundColor: Colors.teal,
                                                            ),
                                                            onPressed: () => Navigator.pop(
                                                              ctx,
                                                              ctrl.text.trim(),
                                                            ),
                                                            child: const Text(
                                                              'Simpan',
                                                              style: TextStyle(color: Colors.white),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                );
                                                if (custom != null &&
                                                    custom.isNotEmpty) {
                                                  await service.setBallIcon(
                                                    custom,
                                                  );
                                                }
                                              },
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 15,
                                              ),
                                              label: const Text(
                                                'Kustom',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    Colors.teal[700],
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            for (final icon in presetIcons)
                                              ChoiceChip(
                                                selected:
                                                    service.ballIcon == icon,
                                                selectedColor: Colors.teal
                                                    .withValues(alpha: 0.18),
                                                label: icon == 'bolt'
                                                    ? const Icon(
                                                        Icons.bolt_rounded,
                                                        size: 18,
                                                        color: Colors.indigo,
                                                      )
                                                    : Text(
                                                        icon,
                                                        style: const TextStyle(
                                                          fontSize: 16,
                                                        ),
                                                      ),
                                                onSelected: (_) =>
                                                    service.setBallIcon(icon),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          dense: true,
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.teal.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.dns_rounded,
                              color: Colors.teal,
                              size: 19,
                            ),
                          ),
                          title: const Text(
                            'MyServer',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: const Text(
                            'Akses MyDocuments dari browser atau aplikasi lain via jaringan lokal.',
                            style: TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                          trailing: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Colors.grey,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MyServerScreen(),
                                settings: const RouteSettings(name: 'MyServer'),
                              ),
                            );
                          },
                        ),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.indigo.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.storage,
                              color: Colors.indigo,
                              size: 19,
                            ),
                          ),
                          title: const Text(
                            'Data Center',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: const Text(
                            'Backup, restore, dan berbagi data antar perangkat.',
                            style: TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                          trailing: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Colors.grey,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const DataCenterScreen(),
                                settings: const RouteSettings(name: 'DataCenter'),
                              ),
                            );
                          },
                        ),
                      ]),
                      const SizedBox(height: 16),

                      // 3. Tampilan Checklist
                      _buildSectionHeader(
                        Icons.checklist_rounded,
                        'Tampilan Checklist',
                        Colors.teal[700]!,
                      ),
                      _buildCard([
                        _buildSwitchTile(
                          title: 'Tutup seksi secara default',
                          subtitle:
                              'Seksi dimulai dalam kondisi terlipat saat halaman detail checklist dibuka.',
                          value: _sectionDefaultCollapsed,
                          onChanged: _handleSectionDefaultCollapsedToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Ingat status lipatan seksi',
                          subtitle:
                              'Simpan status terbuka/terlipat masing-masing seksi antar sesi.',
                          value: _sectionRememberCollapseState,
                          onChanged: _handleSectionRememberCollapseStateToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Checklist Groups: Tutup seksi secara default',
                          subtitle:
                              'Seksi dimulai dalam kondisi terlipat saat layar Checklist Groups dibuka (bukan Checklist Detail).',
                          value: _checklistGroupsDefaultCollapsed,
                          onChanged:
                              _handleChecklistGroupsDefaultCollapsedToggle,
                        ),
                      ]),
                      const SizedBox(height: 16),

                      // 4. Tampilan Sections
                      _buildSectionHeader(
                        Icons.view_agenda_outlined,
                        'Tampilan Sections (Notes, Prompt, Dokumen)',
                        Colors.teal[700]!,
                      ),
                      _buildCard([
                        _buildSwitchTile(
                          title: 'Tutup seksi secara default',
                          subtitle:
                              'Seksi dimulai dalam kondisi terlipat saat halaman utama Notes, Prompt, atau Dokumen dibuka.',
                          value: _sectionsDefaultCollapsed,
                          onChanged: _handleSectionsDefaultCollapsedToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Ingat status lipatan seksi',
                          subtitle:
                              'Simpan status terbuka/terlipat masing-masing seksi antar sesi.',
                          value: _sectionsRememberCollapseState,
                          onChanged: _handleSectionsRememberCollapseStateToggle,
                        ),
                      ]),
                      const SizedBox(height: 16),

                      // 5. Pembukaan File Multimedia
                      _buildSectionHeader(
                        Icons.perm_media_rounded,
                        'Pembukaan File Multimedia',
                        Colors.indigo[700]!,
                      ),
                      _buildCard([
                        _buildSwitchTile(
                          title: 'Buka Gambar dengan Dialog Internal',
                          subtitle: _openImageInternal
                              ? 'Internal: Gambar langsung tampil di dialog cepat.'
                              : 'Eksternal: Gambar dibuka dengan aplikasi luar.',
                          value: _openImageInternal,
                          onChanged: (val) async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool(
                              MultimediaOpenerService.prefOpenImageInternal,
                              val,
                            );
                            if (mounted) {
                              setState(() => _openImageInternal = val);
                            }
                          },
                        ),
                        _buildSwitchTile(
                          title: 'Buka Audio dengan Dialog Internal',
                          subtitle: _openAudioInternal
                              ? 'Internal: Audio diputar langsung di dialog pemutar.'
                              : 'Eksternal: Audio dibuka dengan aplikasi luar.',
                          value: _openAudioInternal,
                          onChanged: (val) async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool(
                              MultimediaOpenerService.prefOpenAudioInternal,
                              val,
                            );
                            if (mounted) {
                              setState(() => _openAudioInternal = val);
                            }
                          },
                        ),
                        _buildSwitchTile(
                          title: 'Buka PDF dengan Dialog Internal',
                          subtitle: _openPdfInternal
                              ? 'Internal: PDF ditampilkan langsung di dialog penampil.'
                              : 'Eksternal: PDF dibuka dengan aplikasi luar.',
                          value: _openPdfInternal,
                          onChanged: (val) async {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool(
                              MultimediaOpenerService.prefOpenPdfInternal,
                              val,
                            );
                            if (mounted) setState(() => _openPdfInternal = val);
                          },
                        ),
                      ]),
                      const SizedBox(height: 16),

                      // 6. Fitur Eksperimental
                      _buildSectionHeader(
                        Icons.science_outlined,
                        'Fitur Eksperimental',
                        Colors.deepPurple[700]!,
                      ),
                      _buildCard([
                        _buildSwitchTile(
                          title: 'Tampilkan Random Generator',
                          subtitle:
                              'Aktifkan menu pembuatan angka/kategori acak di laci navigasi.',
                          value: _enableRandomGenerator,
                          activeColor: Colors.deepPurple,
                          onChanged: _handleRandomGeneratorToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Ad Banner Showcase',
                          subtitle:
                              'Tampilkan semua slot banner iklan sekaligus dalam satu layar.',
                          value: _enableAdBannerShowcase,
                          activeColor: Colors.deepPurple,
                          onChanged: _handleAdBannerShowcaseToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Tampilkan MyQuiz',
                          subtitle:
                              'Aktifkan menu fitur MyQuiz di laci navigasi.',
                          value: _enableMyQuiz,
                          activeColor: Colors.deepPurple,
                          onChanged: _handleMyQuizToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Tampilkan Info Iklan Saat Buka Aplikasi',
                          subtitle:
                              'Menampilkan pesan dukungan iklan setiap kali aplikasi baru dibuka.',
                          value: _showAdNoticeOnStartup,
                          activeColor: Colors.deepPurple,
                          onChanged: _handleShowAdNoticeToggle,
                        ),
                        _buildSwitchTile(
                          title: 'Kutipan Default',
                          subtitle:
                              'Tampilkan kutipan bawaan di bawah Jurnal Hari Ini.',
                          value: _useDefaultQuotes,
                          activeColor: Colors.deepPurple,
                          onChanged: (val) async {
                            setState(() => _useDefaultQuotes = val);
                            await _quoteService.setDefaultQuotesEnabled(val);
                          },
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.format_quote_rounded,
                            color: Colors.deepPurple,
                          ),
                          title: const Text(
                            'Kelola Kutipan Kustom',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${_customQuotes.length} kutipan tersimpan',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _openManageQuotesDialog,
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),

            // ==================== FOOTER ACTIONS ====================
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFE8ECF4)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.grey[700],
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      widget.onSave(_tempSelection);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Simpan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openManageQuotesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) => BasePopupDialog(
          title: const Row(
            children: [
              Icon(Icons.format_quote_rounded, color: Colors.white, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Kelola Kutipan',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          themeColor: Colors.deepPurple,
          titleColor: Colors.white,
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 400),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(12),
              children: [
                Text(
                  'Kutipan Kustom (${_customQuotes.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.deepPurple,
                  ),
                ),
                const SizedBox(height: 6),
                if (_customQuotes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Belum ada kutipan kustom. Tekan "Tambah" untuk menambahkan.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  )
                else
                  ...List.generate(_customQuotes.length, (index) {
                    final quote = _customQuotes[index];
                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          title: Text(
                            quote.text,
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: quote.author.trim().isNotEmpty
                              ? Text(
                                  '— ${quote.author.trim()}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontStyle: FontStyle.italic,
                                  ),
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 20,
                                  color: Colors.indigo,
                                ),
                                onPressed: () async {
                                  final edited = await _showQuoteEditorDialog(
                                    initialQuote: quote,
                                    title: 'Ubah Kutipan',
                                  );
                                  if (edited != null) {
                                    setState(
                                      () => _customQuotes[index] = edited,
                                    );
                                    setModalState(() {});
                                    await _quoteService.saveCustomQuotes(
                                      _customQuotes,
                                    );
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: Colors.redAccent,
                                ),
                                onPressed: () async {
                                  final confirm = await ConfirmDialog.show(
                                    context: context,
                                    title: 'Hapus Kutipan?',
                                    message:
                                        'Apakah Anda yakin ingin menghapus kutipan ini?',
                                  );
                                  if (confirm) {
                                    setState(
                                      () => _customQuotes.removeAt(index),
                                    );
                                    setModalState(() {});
                                    await _quoteService.saveCustomQuotes(
                                      _customQuotes,
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                      ],
                    );
                  }),
                const SizedBox(height: 14),
                Text(
                  'Kutipan Default (${QuoteService.defaultQuotes.length}) • Hanya Baca',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: _useDefaultQuotes ? Colors.teal[700] : Colors.grey,
                  ),
                ),
                const SizedBox(height: 6),
                ...QuoteService.defaultQuotes.map(
                  (quote) => Column(
                    children: [
                      ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                        ),
                        title: Text(
                          quote.text,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _useDefaultQuotes
                                ? Colors.black87
                                : Colors.grey,
                          ),
                        ),
                        subtitle: Text(
                          '— ${quote.author}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  ),
                ),
              ],
            ),
          ),
          footer: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Tutup'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    final added = await _showQuoteEditorDialog(
                      title: 'Tambah Kutipan',
                    );
                    if (added != null) {
                      setState(() => _customQuotes.add(added));
                      setModalState(() {});
                      await _quoteService.saveCustomQuotes(_customQuotes);
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<QuoteItem?> _showQuoteEditorDialog({
    QuoteItem? initialQuote,
    required String title,
  }) async {
    final textController = TextEditingController(
      text: initialQuote?.text ?? '',
    );
    final authorController = TextEditingController(
      text: initialQuote?.author ?? '',
    );
    return showDialog<QuoteItem>(
      context: context,
      builder: (dialogCtx) => BasePopupDialog(
        title: Row(
          children: [
            const Icon(Icons.edit_note, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        themeColor: Colors.deepPurple,
        titleColor: Colors.white,
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textController,
                maxLines: 3,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Teks Kutipan',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: authorController,
                decoration: const InputDecoration(
                  labelText: 'Nama Pembuat (Opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        footer: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Batal'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  final text = textController.text.trim();
                  if (text.isNotEmpty) {
                    Navigator.pop(
                      dialogCtx,
                      QuoteItem(
                        text: text,
                        author: authorController.text.trim(),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
