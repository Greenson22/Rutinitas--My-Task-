// lib/core/presentation/widgets/drawer_menu.dart

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart'; // IMPORT SHAREDPREFERENCES
import '../../../features/checklist/presentation/checklist_screen/checklist_screen.dart';
import '../../../features/notes/presentation/screens/note_screen.dart';
import '../../../features/jurnal_aktivitas/presentation/screens/jurnal_aktivitas_screen.dart';
import '../../../features/prompt/presentation/screens/prompt_screen.dart';
import '../../../features/data_center/presentation/data_center_screen.dart';
import '../../../features/about/presentation/pages/about_page.dart';
import 'package:rutinitasku/core/presentation/widgets/settings_dialog.dart';
import '../../../features/random/presentation/screens/random_screen.dart'; // IMPORT SCREEN BARU
import '../../../features/documents/presentation/screens/document_screen.dart'; // IMPORT SKRIN MYDOCUMENTS BARU
import '../../../features/ad_banner_showcase/presentation/screens/ad_banner_showcase_screen.dart';
import '../../../features/my_quiz/presentation/screens/my_quiz_screen.dart';
import '../../services/storage_service.dart';
import 'task_master_entry.dart';

class DrawerMenu extends StatefulWidget {
  final bool isDailyActive;
  final bool isJurnalActive;
  final bool isDataCenterActive;
  final bool isPromptActive;
  final bool isNotesActive;
  final bool isRandomActive; // TAMBAHKAN PROPERTI INI
  final bool isDocumentsActive; // TAMBAHKAN PROPERTI UNTUK DOCUMENTS
  final bool isMyQuizActive;
  final bool isAdShowcaseActive;

  const DrawerMenu({
    super.key,
    this.isDailyActive = false,
    this.isJurnalActive = false,
    this.isDataCenterActive = false,
    this.isPromptActive = false,
    this.isNotesActive = false,
    this.isRandomActive = false, // BERI DEFAULT VALUE FALSE
    this.isDocumentsActive = false, // BERI DEFAULT VALUE FALSE UNTUK DOCUMENTS
    this.isMyQuizActive = false,
    this.isAdShowcaseActive = false,
  });

  @override
  State<DrawerMenu> createState() => _DrawerMenuState();
}

class _DrawerMenuState extends State<DrawerMenu> {
  final StorageService _storageService = StorageService();
  String _selectedBaseDir = 'Documents';
  bool _showRandomGeneratorMenu = false; // State visibilitas Random Generator
  bool _showAdBannerShowcaseMenu = false; // State visibilitas Ad Banner Showcase
  bool _showMyQuizMenu = false; // State visibilitas MyQuiz

  @override
  void initState() {
    super.initState();
    _loadBaseDir();
    _checkRandomMenuVisibility(); // Jalankan pengecekan visibilitas menu
    _checkAdShowcaseMenuVisibility();
    _checkMyQuizMenuVisibility();
  }

  Future<void> _loadBaseDir() async {
    String baseDir = await _storageService.getBaseDirSetting();
    if (mounted) setState(() => _selectedBaseDir = baseDir);
  }

  // Fungsi pengecekan visibilitas menu berdasarkan Shared Preferences (default: false)
  Future<void> _checkRandomMenuVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    final isAllowed = prefs.getBool('enable_random_generator') ?? false;
    if (mounted) {
      setState(() {
        _showRandomGeneratorMenu = isAllowed;
      });
    }
  }

  Future<void> _checkAdShowcaseMenuVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    final isAllowed = prefs.getBool('enable_ad_banner_showcase') ?? false;
    if (mounted) {
      setState(() {
        _showAdBannerShowcaseMenu = isAllowed;
      });
    }
  }

  Future<void> _checkMyQuizMenuVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    final isAllowed = prefs.getBool('enable_my_quiz') ?? false;
    if (mounted) {
      setState(() {
        _showMyQuizMenu = isAllowed;
      });
    }
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => SettingsDialog(
        currentBaseDir: _selectedBaseDir,
        onSave: (newDir) async {
          await _storageService.saveBaseDirSetting(newDir);
          if (mounted) {
            setState(() => _selectedBaseDir = newDir);
            _reloadActiveScreen();
          }
        },
        onEncryptionToggled: () {
          if (mounted) {
            _reloadActiveScreen();
          }
        },
      ),
    ).then((_) {
      // Refresh visibilitas menu setelah dialog pengaturan ditutup
      _checkRandomMenuVisibility();
      _checkAdShowcaseMenuVisibility();
    });
  }

  // Helper untuk navigasi ulang setelah pengaturan berubah
  void _reloadActiveScreen() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => widget.isDailyActive
            ? const DailyScreen()
            : widget.isJurnalActive
            ? const JurnalAktivitasScreen()
            : widget.isDataCenterActive
            ? const DataCenterScreen()
            : widget.isPromptActive
            ? const PromptScreen()
            : widget.isNotesActive
            ? const NotesScreen()
            : widget.isRandomActive
            ? const RandomScreen() // DUKUNG REFRESH DI RANDOM SCREEN
            : widget.isDocumentsActive
            ? const MyDocumentsScreen() // DUKUNG REFRESH DI DOCUMENTS SCREEN
            : widget.isAdShowcaseActive
            ? const AdBannerShowcaseScreen()
            : const TaskMasterEntry(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.indigo[900]!, Colors.indigo[600]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/icon/icon.png',
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return CircleAvatar(
                          radius: 26,
                          backgroundColor: Colors.white,
                          child: Icon(
                            Icons.assignment_turned_in,
                            color: Colors.indigo[900],
                            size: 28,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'My Tasks',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Rutinitasku Workspace',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 1. Menu Task Master (Utama)
          _buildMenuTile(
            icon: Icons.format_list_bulleted,
            title: 'Task Master',
            isActive:
                !widget.isDailyActive &&
                !widget.isJurnalActive &&
                !widget.isDataCenterActive &&
                !widget.isPromptActive &&
                !widget.isNotesActive &&
                !widget.isRandomActive &&
                !widget.isDocumentsActive &&
                !widget.isAdShowcaseActive,
            onTap: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => const TaskMasterEntry(),
                ),
              );
            },
          ),

          // 2. Menu My Checklist
          _buildMenuTile(
            icon: Icons.checklist_rtl,
            title: 'MyChecklist',
            isActive: widget.isDailyActive,
            onTap: () {
              Navigator.pop(context);
              if (!widget.isDailyActive) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const DailyScreen()),
                );
              }
            },
          ),

          // 3. Menu Catatan
          _buildMenuTile(
            icon: Icons.note_alt_outlined,
            title: 'MyNote',
            isActive: widget.isNotesActive,
            onTap: () {
              Navigator.pop(context);
              if (!widget.isNotesActive) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const NotesScreen()),
                );
              }
            },
          ),

          // 4. Menu Prompt
          _buildMenuTile(
            icon: Icons.psychology_alt,
            title: 'MyPrompt',
            isActive: widget.isPromptActive,
            onTap: () {
              Navigator.pop(context);
              if (!widget.isPromptActive) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const PromptScreen()),
                );
              }
            },
          ),

          // 5. BARU: Menu MyDocuments
          _buildMenuTile(
            icon: Icons.description_outlined,
            title: 'MyDocuments',
            isActive: widget.isDocumentsActive,
            onTap: () {
              Navigator.pop(context);
              if (!widget.isDocumentsActive) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const MyDocumentsScreen(),
                  ),
                );
              }
            },
          ),

          // Menu MyQuiz (Dikondisikan berdasarkan pengaturan Fitur Eksperimental)
          if (_showMyQuizMenu)
            _buildMenuTile(
              icon: Icons.quiz_outlined,
              title: 'MyQuiz',
              isActive: widget.isMyQuizActive,
              onTap: () {
                Navigator.pop(context);
                if (!widget.isMyQuizActive) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MyQuizScreen(),
                    ),
                  );
                }
              },
            ),

          // 6. Menu Jurnal Aktivitas (Dipindahkan setelah My Documents)
          _buildMenuTile(
            icon: Icons.menu_book,
            title: 'Activity Jurnal',
            isActive: widget.isJurnalActive,
            onTap: () {
              Navigator.pop(context);
              if (!widget.isJurnalActive) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const JurnalAktivitasScreen(),
                  ),
                );
              }
            },
          ),

          // 7. Menu Random Generator (Dikondisikan berdasarkan pengaturan Fitur Eksperimental)
          if (_showRandomGeneratorMenu)
            _buildMenuTile(
              icon: Icons.casino_outlined,
              title: 'Random Generator',
              isActive: widget.isRandomActive,
              onTap: () {
                Navigator.pop(context);
                if (!widget.isRandomActive) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RandomScreen(),
                    ),
                  );
                }
              },
            ),

          // Menu Ad Banner Showcase (Dikondisikan berdasarkan pengaturan Fitur Eksperimental)
          if (_showAdBannerShowcaseMenu)
            _buildMenuTile(
              icon: Icons.view_carousel_outlined,
              title: 'Ad Banner Showcase',
              isActive: widget.isAdShowcaseActive,
              onTap: () {
                Navigator.pop(context);
                if (!widget.isAdShowcaseActive) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AdBannerShowcaseScreen(),
                    ),
                  );
                }
              },
            ),

          // 8. Menu Data Center (Utilitas Penyimpanan)
          _buildMenuTile(
            icon: Icons.storage,
            title: 'Data Center',
            isActive: widget.isDataCenterActive,
            onTap: () {
              Navigator.pop(context);
              if (!widget.isDataCenterActive) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const DataCenterScreen(),
                  ),
                );
              }
            },
          ),

          const Divider(),

          // 9. Settings
          ListTile(
            leading: Icon(Icons.settings_outlined, color: Colors.blueGrey[700]),
            title: const Text(
              'Settings',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              _selectedBaseDir,
              style: TextStyle(fontSize: 11, color: Colors.blueGrey[400]),
            ),
            onTap: () {
              Navigator.pop(context);
              _showSettingsDialog();
            },
          ),

          const Divider(),

          // 10. About
          ListTile(
            leading: const Icon(Icons.info_outline, color: Colors.orangeAccent),
            title: const Text(
              'About',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            onTap: () {
              Navigator.pop(context);
              showDialog(
                context: context,
                builder: (context) => const Dialog(
                  child: SizedBox(width: 500, height: 650, child: AboutPage()),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: isActive
            ? Colors.indigo.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: isActive
                  ? Border.all(color: Colors.indigo.withValues(alpha: 0.25))
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.indigo.withValues(alpha: 0.16)
                        : Colors.grey.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    color: isActive ? Colors.indigo[700] : Colors.blueGrey[600],
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isActive ? Colors.indigo[900] : Colors.black87,
                      fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (isActive)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.indigo[600],
                    size: 18,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
