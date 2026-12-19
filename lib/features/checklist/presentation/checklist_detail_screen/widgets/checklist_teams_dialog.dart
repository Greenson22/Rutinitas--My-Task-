import 'package:flutter/material.dart';
import '../../../../../core/presentation/widgets/app_popup_menu.dart';
import '../../../../../core/presentation/widgets/base_popup_dialog.dart';
import '../../../../../core/presentation/widgets/confirm_dialog.dart';
import '../../../data/models/daily_model.dart';

class ChecklistTeamsDialog extends StatefulWidget {
  final List<ChecklistTeam> teams;
  final List<DailySubject> subjects;
  final ValueChanged<DailySubject> onOpenSubject;
  final Future<void> Function(ChecklistTeam team, String newName) onRenameTeam;
  final Future<void> Function(ChecklistTeam team) onDeleteTeam;
  final Future<void> Function(ChecklistTeam team, String subjectId)
      onRemoveMember;
  final Future<String> Function(
    ChecklistTeam team,
    List<DailySubject> members,
  ) onResetTeam;
  final Future<String> Function(
    ChecklistTeam team,
    List<DailySubject> members,
  ) onSaveTodayTeam;

  const ChecklistTeamsDialog({
    super.key,
    required this.teams,
    required this.subjects,
    required this.onOpenSubject,
    required this.onRenameTeam,
    required this.onDeleteTeam,
    required this.onRemoveMember,
    required this.onResetTeam,
    required this.onSaveTodayTeam,
  });

  static Future<String?> showNameInputDialog({
    required BuildContext context,
    required String title,
    required IconData icon,
    required String confirmText,
    String initialValue = '',
    String? helperText,
    String? hintText,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _TeamNameInputDialog(
        title: title,
        icon: icon,
        confirmText: confirmText,
        initialValue: initialValue,
        helperText: helperText,
        hintText: hintText,
      ),
    );
  }

  static Future<void> show({
    required BuildContext context,
    required List<ChecklistTeam> teams,
    required List<DailySubject> subjects,
    required ValueChanged<DailySubject> onOpenSubject,
    required Future<void> Function(ChecklistTeam team, String newName)
        onRenameTeam,
    required Future<void> Function(ChecklistTeam team) onDeleteTeam,
    required Future<void> Function(ChecklistTeam team, String subjectId)
        onRemoveMember,
    required Future<String> Function(
      ChecklistTeam team,
      List<DailySubject> members,
    ) onResetTeam,
    required Future<String> Function(
      ChecklistTeam team,
      List<DailySubject> members,
    ) onSaveTodayTeam,
  }) {
    return showDialog(
      context: context,
      builder: (_) => ChecklistTeamsDialog(
        teams: teams,
        subjects: subjects,
        onOpenSubject: onOpenSubject,
        onRenameTeam: onRenameTeam,
        onDeleteTeam: onDeleteTeam,
        onRemoveMember: onRemoveMember,
        onResetTeam: onResetTeam,
        onSaveTodayTeam: onSaveTodayTeam,
      ),
    );
  }

  @override
  State<ChecklistTeamsDialog> createState() => _ChecklistTeamsDialogState();
}

class _ChecklistTeamsDialogState extends State<ChecklistTeamsDialog> {
  final Set<String> _expandedTeamIds = {};

  Future<void> _showRenameDialog(ChecklistTeam team) async {
    final newName = await ChecklistTeamsDialog.showNameInputDialog(
      context: context,
      title: 'Ubah Nama Team',
      icon: Icons.edit_rounded,
      confirmText: 'Simpan',
      initialValue: team.name,
    );
    if (newName != null && newName.isNotEmpty && newName != team.name) {
      await widget.onRenameTeam(team, newName);
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmDeleteTeam(ChecklistTeam team) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Hapus Team?',
      message:
          'Team "${team.name}" akan dihapus. Card checklist di dalamnya tidak akan ikut terhapus.',
      confirmText: 'Hapus',
      themeColor: Colors.redAccent,
    );
    if (!confirmed) return;
    await widget.onDeleteTeam(team);
    if (mounted) setState(() {});
  }

  Future<void> _confirmRemoveMember(
    ChecklistTeam team,
    DailySubject subject,
  ) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Keluarkan dari Team?',
      message:
          'Checklist "${subject.subjectName}" akan dikeluarkan dari team "${team.name}". Card checklist tidak akan terhapus.',
      confirmText: 'Keluarkan',
      themeColor: Colors.orange[800]!,
    );
    if (!confirmed) return;
    await widget.onRemoveMember(team, subject.id);
    if (mounted) setState(() {});
  }

  Future<void> _confirmResetTeam(
    ChecklistTeam team,
    List<DailySubject> members,
  ) async {
    if (members.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Team "${team.name}" tidak memiliki checklist.'),
          backgroundColor: Colors.orange[800],
        ),
      );
      return;
    }
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Reset Semua Checklist?',
      message:
          'Seluruh item pada ${members.length} checklist di dalam team "${team.name}" akan direset ke status "belum" (nilai 0). Riwayat yang sudah tersimpan tetap aman.',
      confirmText: 'Ya, Reset',
      themeColor: Colors.teal[700]!,
      icon: Icons.restart_alt_rounded,
    );
    if (!confirmed) return;
    final summary = await widget.onResetTeam(team, members);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(summary),
        backgroundColor: Colors.teal[700],
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _handleSaveTodayTeam(
    ChecklistTeam team,
    List<DailySubject> members,
  ) async {
    final summary = await widget.onSaveTodayTeam(team, members);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(summary),
        backgroundColor: Colors.indigo[700],
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subjectMap = {for (final s in widget.subjects) s.id: s};

    return BasePopupDialog(
      title: const Row(
        children: [
          Icon(Icons.groups_rounded, color: Colors.white, size: 22),
          SizedBox(width: 8),
          Text(
            'Daftar Team',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
      themeColor: Colors.teal[700]!,
      titleColor: Colors.white,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: widget.teams.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.groups_outlined, size: 48, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'Belum ada team',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Masuk mode pilih (tekan lama card checklist), lalu pilih opsi "Jadikan Team" pada menu titik tiga di AppBar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: Colors.grey),
                    ),
                  ],
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(12),
                itemCount: widget.teams.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final team = widget.teams[index];
                  final members = team.subjectIds
                      .map((id) => subjectMap[id])
                      .whereType<DailySubject>()
                      .toList();
                  final isExpanded = _expandedTeamIds.contains(team.id);

                  return Card(
                    margin: EdgeInsets.zero,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: Colors.teal.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.teal[50],
                            child: Icon(
                              Icons.groups_rounded,
                              size: 18,
                              color: Colors.teal[800],
                            ),
                          ),
                          title: Text(
                            team.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text('${members.length} checklist'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isExpanded
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                color: Colors.grey[700],
                              ),
                              AppPopupMenuButton<String>(
                                tooltip: 'Opsi Team',
                                onSelected: (val) {
                                  if (val == 'save_today') {
                                    _handleSaveTodayTeam(team, members);
                                  } else if (val == 'reset') {
                                    _confirmResetTeam(team, members);
                                  } else if (val == 'rename') {
                                    _showRenameDialog(team);
                                  } else if (val == 'delete') {
                                    _confirmDeleteTeam(team);
                                  }
                                },
                                items: [
                                  if (members.any((s) => s.isMonitorMode))
                                    const AppPopupMenuItemData<String>(
                                      value: 'save_today',
                                      icon: Icons.save_alt_rounded,
                                      label: 'Simpan Hari Ini',
                                    ),
                                  const AppPopupMenuItemData<String>(
                                    value: 'reset',
                                    icon: Icons.restart_alt_rounded,
                                    label: 'Reset',
                                  ),
                                  const AppPopupMenuItemData<String>(
                                    value: 'rename',
                                    icon: Icons.edit_outlined,
                                    label: 'Ubah Nama',
                                    showDividerBefore: true,
                                  ),
                                  const AppPopupMenuItemData<String>(
                                    value: 'delete',
                                    icon: Icons.delete_outline,
                                    label: 'Hapus Team',
                                    isDestructive: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () {
                            setState(() {
                              if (isExpanded) {
                                _expandedTeamIds.remove(team.id);
                              } else {
                                _expandedTeamIds.add(team.id);
                              }
                            });
                          },
                        ),
                        if (isExpanded) ...[
                          const Divider(height: 1),
                          if (members.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(12),
                              child: Text(
                                'Tidak ada checklist tersisa di team ini.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          else
                            ...members.map(
                              (subj) => ListTile(
                                dense: true,
                                leading: Text(
                                  subj.icon,
                                  style: const TextStyle(fontSize: 18),
                                ),
                                title: Text(
                                  subj.subjectName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                  ),
                                  tooltip: 'Keluarkan dari team',
                                  onPressed: () =>
                                      _confirmRemoveMember(team, subj),
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  widget.onOpenSubject(subj);
                                },
                              ),
                            ),
                        ],
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _TeamNameInputDialog extends StatefulWidget {
  final String title;
  final IconData icon;
  final String confirmText;
  final String initialValue;
  final String? helperText;
  final String? hintText;

  const _TeamNameInputDialog({
    required this.title,
    required this.icon,
    required this.confirmText,
    required this.initialValue,
    this.helperText,
    this.hintText,
  });

  @override
  State<_TeamNameInputDialog> createState() => _TeamNameInputDialogState();
}

class _TeamNameInputDialogState extends State<_TeamNameInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isNotEmpty) {
      Navigator.pop(context, trimmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BasePopupDialog(
      title: Row(
        children: [
          Icon(widget.icon, color: Colors.white, size: 22),
          const SizedBox(width: 8),
          Text(
            widget.title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
      themeColor: Colors.teal[700]!,
      titleColor: Colors.white,
      content: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.helperText != null) ...[
              Text(
                widget.helperText!,
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Nama Team',
                hintText: widget.hintText,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal[700],
                foregroundColor: Colors.white,
              ),
              onPressed: _submit,
              child: Text(widget.confirmText),
            ),
          ],
        ),
      ),
    );
  }
}
