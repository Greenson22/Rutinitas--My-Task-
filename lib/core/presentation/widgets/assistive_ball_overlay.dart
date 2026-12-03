// lib/core/presentation/widgets/assistive_ball_overlay.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../services/assistive_ball_service.dart';
import '../../services/storage_service.dart';
import '../../../features/checklist/data/models/daily_model.dart';
import '../../../features/checklist/presentation/checklist_detail_screen/checklist_detail_screen.dart';
import '../../../features/documents/data/models/document_model.dart';
import '../../../features/documents/presentation/screens/document_detail_screen.dart';
import '../../../features/prompt/data/models/prompt_model.dart';
import '../../../features/prompt/presentation/screens/prompt_detail_screen.dart';
import '../../../features/notes/models/note_model.dart';
import '../../../features/notes/presentation/screens/note_detail_screen.dart';
import 'task_master_entry.dart';
import '../../../features/checklist/presentation/checklist_screen/checklist_screen.dart';
import '../../../features/notes/presentation/screens/note_screen.dart';
import '../../../features/documents/presentation/screens/document_screen.dart';
import '../../../features/jurnal_aktivitas/presentation/screens/jurnal_aktivitas_screen.dart';
import '../../../features/prompt/presentation/screens/prompt_screen.dart';
import '../../../features/random/presentation/screens/random_screen.dart';

class _MainPageTarget {
  final String title;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;

  const _MainPageTarget({
    required this.title,
    required this.icon,
    required this.color,
    required this.builder,
  });
}

/// Overlay global yang menampilkan Bola Bantuan mengambang (draggable)
/// dan menu teleport cepat ke halaman utama maupun halaman yang disematkan.
class AssistiveBallOverlay extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  const AssistiveBallOverlay({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  @override
  State<AssistiveBallOverlay> createState() => _AssistiveBallOverlayState();
}

class _AssistiveBallOverlayState extends State<AssistiveBallOverlay> {
  Offset _position = const Offset(8, 160);
  bool _isDragging = false;
  bool _isMenuOpen = false;
  bool _isMainPagesExpanded = false;
  bool _isPinnedPagesExpanded = false;
  bool _isEditPinnedMode = false;

  static final List<_MainPageTarget> _mainPages = [
    _MainPageTarget(
      title: 'Task Master',
      icon: Icons.task_alt_rounded,
      color: Colors.indigo,
      builder: (_) => const TaskMasterEntry(),
    ),
    _MainPageTarget(
      title: 'My Checklist',
      icon: Icons.checklist_rounded,
      color: Colors.teal,
      builder: (_) => const DailyScreen(),
    ),
    _MainPageTarget(
      title: 'My Notes',
      icon: Icons.note_alt_rounded,
      color: Colors.amber.shade700,
      builder: (_) => const NotesScreen(),
    ),
    _MainPageTarget(
      title: 'My Documents',
      icon: Icons.folder_copy_rounded,
      color: Colors.blue.shade700,
      builder: (_) => const MyDocumentsScreen(),
    ),
    _MainPageTarget(
      title: 'Jurnal Aktivitas',
      icon: Icons.book_rounded,
      color: Colors.deepPurple,
      builder: (_) => const JurnalAktivitasScreen(),
    ),
    _MainPageTarget(
      title: 'Prompt',
      icon: Icons.auto_awesome_rounded,
      color: Colors.pink.shade600,
      builder: (_) => const PromptScreen(),
    ),
    _MainPageTarget(
      title: 'Random',
      icon: Icons.casino_rounded,
      color: Colors.deepOrange,
      builder: (_) => const RandomScreen(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    AssistiveBallService.instance.init();
  }

  void _teleportTo(WidgetBuilder builder) {
    setState(() => _isMenuOpen = false);
    final nav = widget.navigatorKey.currentState;
    if (nav == null) return;
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: builder),
      (route) => false,
    );
  }

  Future<void> _teleportToPinned(PinnedPageItem item) async {
    WidgetBuilder? builder = AssistiveBallService.instance.getRouteBuilder(item);

    // Fallback persisten setelah aplikasi dibuka ulang
    if (builder == null) {
      if (item.routeType == 'checklist_detail') {
        try {
          final storage = StorageService();
          final baseDir = await storage.getBaseDirSetting();
          final files = await storage.getAllChecklistGroups(baseDir);
          final groups = <ChecklistGroup>[];
          ChecklistGroup? targetGroup;
          for (final file in files) {
            final content = await file.readAsString();
            if (content.isEmpty) continue;
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            final group = ChecklistGroup.fromJson(decoded);
            groups.add(group);
            if (group.id == item.payload || group.groupName == item.title) {
              targetGroup = group;
            }
          }
          if (targetGroup != null) {
            final found = targetGroup;
            builder = (_) => ChecklistDetailScreen(
              group: found,
              baseDir: baseDir,
              allAvailableGroups: groups,
            );
          }
        } catch (_) {}
      } else if (item.routeType == 'document_detail') {
        try {
          final parts = item.payload.split('|');
          final groupId = parts.isNotEmpty ? parts[0] : '';
          final folderId = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null;
          final storage = StorageService();
          final baseDir = await storage.getBaseDirSetting();
          final files = await storage.getAllDocumentGroups(baseDir);
          DocumentGroup? targetGroup;
          for (final file in files) {
            final content = await file.readAsString();
            if (content.isEmpty) continue;
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            final group = DocumentGroup.fromJson(decoded);
            if (group.id == groupId) {
              targetGroup = group;
              break;
            }
          }
          if (targetGroup != null) {
            final found = targetGroup;
            builder = (_) => DocumentDetailScreen(
              group: found,
              baseDir: baseDir,
              initialFolderId: folderId,
            );
          }
        } catch (_) {}
      } else if (item.routeType == 'prompt_detail') {
        try {
          final storage = StorageService();
          final baseDir = await storage.getBaseDirSetting();
          final files = await storage.getAllPromptGroups(baseDir);
          PromptGroup? targetGroup;
          for (final file in files) {
            final content = await file.readAsString();
            if (content.isEmpty) continue;
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            final group = PromptGroup.fromJson(decoded);
            if (group.id == item.payload || group.title == item.title) {
              targetGroup = group;
              break;
            }
          }
          if (targetGroup != null) {
            final found = targetGroup;
            builder = (_) => PromptDetailScreen(promptGroup: found);
          }
        } catch (_) {}
      } else if (item.routeType == 'note_detail') {
        try {
          final storage = StorageService();
          final baseDir = await storage.getBaseDirSetting();
          final files = await storage.getAllNoteGroups(baseDir);
          NoteGroup? targetGroup;
          for (final file in files) {
            final content = await file.readAsString();
            if (content.isEmpty) continue;
            final decoded = jsonDecode(content) as Map<String, dynamic>;
            final group = NoteGroup.fromJson(decoded);
            if (group.id == item.payload || group.groupName == item.title) {
              targetGroup = group;
              break;
            }
          }
          if (targetGroup != null) {
            final found = targetGroup;
            builder = (_) => NoteDetailScreen(noteGroup: found);
          }
        } catch (_) {}
      } else if (item.id == '/' || item.payload == '/' || item.title == 'Task Master') {
        builder = (_) => const TaskMasterEntry();
      } else {
        for (final mainPage in _mainPages) {
          if (mainPage.title == item.title || mainPage.title == item.subtitle) {
            builder = mainPage.builder;
            break;
          }
        }
      }
    }

    if (builder == null) {
      ScaffoldMessenger.maybeOf(widget.navigatorKey.currentContext ?? context)
          ?.showSnackBar(
        SnackBar(
          content: Text('Halaman "${item.title}" belum tersedia.'),
        ),
      );
      return;
    }
    setState(() => _isMenuOpen = false);
    final nav = widget.navigatorKey.currentState;
    if (nav == null) return;
    nav.push(MaterialPageRoute(builder: builder));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AssistiveBallService.instance,
      builder: (context, _) {
        final service = AssistiveBallService.instance;
        if (!service.isEnabled) {
          return widget.child;
        }

        final size = MediaQuery.of(context).size;
        final ballSize = service.ballSize;
        final iconSize = ballSize * 0.5;
        final clampedX = _position.dx.clamp(8.0, (size.width - ballSize - 8).clamp(8.0, double.infinity));
        final clampedY = _position.dy.clamp(40.0, (size.height - ballSize - 24).clamp(40.0, double.infinity));

        return Stack(
          children: [
            widget.child,
            if (_isMenuOpen)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => _isMenuOpen = false),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.45),
                    child: Center(
                      child: GestureDetector(
                        onTap: () {},
                        child: _buildTeleportMenu(context, service),
                      ),
                    ),
                  ),
                ),
              ),
            AnimatedPositioned(
              duration: _isDragging
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              left: clampedX,
              top: clampedY,
              child: GestureDetector(
                onPanStart: (_) => setState(() => _isDragging = true),
                onPanUpdate: (details) {
                  setState(() {
                    _position = Offset(
                      _position.dx + details.delta.dx,
                      _position.dy + details.delta.dy,
                    );
                  });
                },
                onPanEnd: (_) {
                  final centerX = clampedX + ballSize / 2;
                  final targetX = centerX < size.width / 2
                      ? 8.0
                      : (size.width - ballSize - 8.0).clamp(8.0, double.infinity);
                  setState(() {
                    _isDragging = false;
                    _position = Offset(targetX, clampedY);
                  });
                },
                onTap: () => setState(() => _isMenuOpen = !_isMenuOpen),
                child: Material(
                  color: Colors.transparent,
                  elevation: 8,
                  shape: const CircleBorder(),
                  child: Container(
                    width: ballSize,
                    height: ballSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3F51B5), Color(0xFF009688)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.85),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: _isMenuOpen
                          ? Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: iconSize,
                            )
                          : (service.ballIcon == 'bolt' ||
                                service.ballIcon.isEmpty)
                          ? Icon(
                              Icons.bolt_rounded,
                              color: Colors.white,
                              size: iconSize,
                            )
                          : Text(
                              service.ballIcon,
                              style: TextStyle(
                                fontSize: iconSize * 0.92,
                                height: 1.0,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTeleportMenu(BuildContext context, AssistiveBallService service) {
    final pinned = service.pinnedPages;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: MediaQuery.of(context).size.width * 0.88,
      constraints: const BoxConstraints(maxWidth: 400, maxHeight: 520),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF3F51B5), Color(0xFF009688)],
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Bola Bantuan • Teleport Cepat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
                  onPressed: () => setState(() => _isMenuOpen = false),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                ),
              ],
            ),
          ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (service.currentPage != null) ...[
                      Builder(
                        builder: (context) {
                          final current = service.currentPage!;
                          final alreadyPinned = service.isPinned(current.id);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.teal.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.teal.withValues(alpha: 0.3),
                              ),
                            ),
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                alreadyPinned
                                    ? Icons.push_pin_rounded
                                    : Icons.push_pin_outlined,
                                color: Colors.teal,
                              ),
                              title: Text(
                                alreadyPinned
                                    ? 'Halaman ini sudah disematkan'
                                    : 'Pin Halaman Ini',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal,
                                ),
                              ),
                              subtitle: Text(
                                current.title,
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  await service.togglePin(current);
                                  if (!alreadyPinned && mounted) {
                                    setState(() {
                                      _isPinnedPagesExpanded = true;
                                    });
                                  }
                                },
                                child: Text(
                                  alreadyPinned ? 'Lepas' : 'Pin',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                    // Bagian Halaman Utama (Collapsed by default)
                    InkWell(
                      onTap: () => setState(
                        () => _isMainPagesExpanded = !_isMainPagesExpanded,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.apps_rounded,
                              size: 18,
                              color: Colors.blueGrey,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Halaman Utama',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blueGrey,
                                ),
                              ),
                            ),
                            Icon(
                              _isMainPagesExpanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: Colors.blueGrey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isMainPagesExpanded) ...[
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _mainPages.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 3.1,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemBuilder: (context, index) {
                          final page = _mainPages[index];
                          return InkWell(
                            onTap: () => _teleportTo(page.builder),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: page.color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: page.color.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(page.icon, color: page.color, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      page.title,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: page.color,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                    const Divider(height: 20),
                    // Bagian Halaman Tersemat (Collapsed by default, bisa diurutkan)
                    InkWell(
                      onTap: () => setState(
                        () => _isPinnedPagesExpanded = !_isPinnedPagesExpanded,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.push_pin_rounded,
                              size: 18,
                              color: Colors.teal,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Halaman Tersemat (${pinned.length})',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blueGrey,
                                ),
                              ),
                            ),
                            if (pinned.isNotEmpty && _isPinnedPagesExpanded)
                              IconButton(
                                icon: Icon(
                                  _isEditPinnedMode
                                      ? Icons.check_rounded
                                      : Icons.tune_rounded,
                                  size: 18,
                                  color: _isEditPinnedMode
                                      ? Colors.teal
                                      : Colors.blueGrey,
                                ),
                                onPressed: () => setState(
                                  () => _isEditPinnedMode = !_isEditPinnedMode,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                              ),
                            Icon(
                              _isPinnedPagesExpanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: Colors.blueGrey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isPinnedPagesExpanded) ...[
                      const SizedBox(height: 8),
                      if (pinned.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Belum ada halaman disematkan. Buka halaman tertentu lalu tekan Pin di atas.',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        )
                      else if (_isEditPinnedMode)
                        SizedBox(
                          key: ValueKey(
                            'reorder_${pinned.map((e) => e.id).join('_')}',
                          ),
                          height: (pinned.length * 64.0).clamp(64.0, 220.0),
                          child: Overlay(
                            initialEntries: [
                              OverlayEntry(
                                builder: (context) => ReorderableListView.builder(
                                  shrinkWrap: true,
                                  itemCount: pinned.length,
                                  onReorder: (oldIndex, newIndex) =>
                                      service.reorderPinnedPages(oldIndex, newIndex),
                                  itemBuilder: (context, index) {
                                    final item = pinned[index];
                                    return Card(
                                      key: ValueKey(item.id),
                                      margin: const EdgeInsets.only(bottom: 6),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: ListTile(
                                        dense: true,
                                        leading: const Icon(
                                          Icons.drag_handle_rounded,
                                          color: Colors.grey,
                                          size: 20,
                                        ),
                                        title: Text(
                                          item.title,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        subtitle: item.subtitle.isNotEmpty
                                            ? Text(
                                                item.subtitle,
                                                style: const TextStyle(fontSize: 11),
                                              )
                                            : null,
                                        trailing: IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: Colors.redAccent,
                                          ),
                                          tooltip: 'Hapus sematan',
                                          onPressed: () => service.unpinPage(item.id),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...pinned.map(
                          (item) => Card(
                            key: ValueKey(item.id),
                            margin: const EdgeInsets.only(bottom: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.push_pin_rounded,
                                color: Colors.teal,
                                size: 20,
                              ),
                              title: Text(
                                item.title,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: item.subtitle.isNotEmpty
                                  ? Text(
                                      item.subtitle,
                                      style: const TextStyle(fontSize: 11),
                                    )
                                  : null,
                              onTap: () => _teleportToPinned(item),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}
