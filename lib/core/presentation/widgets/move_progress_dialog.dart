import 'package:flutter/material.dart';

/// Dialog progres animasi yang reusable untuk proses pemindahan banyak item/berkas.
class MoveProgressDialog extends StatelessWidget {
  final ValueNotifier<({int current, int total, String itemName})>
  progressNotifier;
  final String title;
  final String unitLabel;

  const MoveProgressDialog({
    super.key,
    required this.progressNotifier,
    this.title = 'Memindahkan Item',
    this.unitLabel = 'item',
  });

  /// Menjalankan proses pemindahan [items] sambil menampilkan dialog progres animasi.
  /// Mengembalikan `true` jika seluruh item berhasil dipindahkan.
  static Future<bool> run<T>({
    required BuildContext context,
    required List<T> items,
    required String Function(T item) itemLabelBuilder,
    required Future<bool> Function(T item) onMoveItem,
    String title = 'Memindahkan Item',
    String unitLabel = 'item',
  }) async {
    if (items.isEmpty) return false;

    final progressNotifier =
        ValueNotifier<({int current, int total, String itemName})>((
          current: 0,
          total: items.length,
          itemName: itemLabelBuilder(items.first),
        ));

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MoveProgressDialog(
        progressNotifier: progressNotifier,
        title: title,
        unitLabel: unitLabel,
      ),
    );

    bool success = true;
    try {
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        progressNotifier.value = (
          current: i + 1,
          total: items.length,
          itemName: itemLabelBuilder(item),
        );
        final itemSuccess = await onMoveItem(item);
        if (!itemSuccess) {
          success = false;
        }
      }
    } catch (e) {
      debugPrint('Gagal memindahkan $unitLabel: $e');
      success = false;
    } finally {
      progressNotifier.dispose();
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    return success;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content:
            ValueListenableBuilder<({int current, int total, String itemName})>(
              valueListenable: progressNotifier,
              builder: (context, progress, _) {
                final ratio = progress.total > 0
                    ? progress.current / progress.total
                    : 0.0;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: ratio),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedRatio, _) {
                        return LinearProgressIndicator(
                          value: animatedRatio,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${progress.current} / ${progress.total} $unitLabel',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.blueGrey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.15, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: Row(
                        key: ValueKey('${progress.current}_${progress.itemName}'),
                        children: [
                          Icon(
                            Icons.insert_drive_file_outlined,
                            size: 16,
                            color: Colors.blueGrey[600],
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              progress.itemName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
      ),
    );
  }
}
