// lib/features/data_center/presentation/widgets/last_restore_banner.dart

import 'package:flutter/material.dart';

class LastRestoreBanner extends StatelessWidget {
  final Map<String, String>? lastRestoreInfo;

  const LastRestoreBanner({super.key, required this.lastRestoreInfo});

  @override
  Widget build(BuildContext context) {
    if (lastRestoreInfo == null) return const SizedBox.shrink();

    // Menentukan skema warna dinamis berdasarkan string sumber data
    final bool isFromServer = lastRestoreInfo!['source']!
        .toLowerCase()
        .contains('server');
    final Color accentColor = isFromServer
        ? Colors.deepPurple[700]!
        : Colors.teal[700]!;
    final Color bgColor = isFromServer
        ? const Color(0xFFF5F3FF)
        : const Color(0xFFF0FDF9);

    final String rawTime = lastRestoreInfo!['time'] ?? '';
    final List<String> timeParts = rawTime.split(' ');
    final String datePart = timeParts.isNotEmpty ? timeParts.first : rawTime;
    final String timePart = timeParts.length > 1 ? timeParts.sublist(1).join(' ') : '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 8.0),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Efek watermark ikon transparan dekoratif di pojok kanan bawah
              Positioned(
                right: -15,
                bottom: -15,
                child: Icon(
                  isFromServer ? Icons.dns_rounded : Icons.folder_zip_rounded,
                  size: 110,
                  color: accentColor.withValues(alpha: 0.06),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isFromServer
                                    ? Icons.dns_outlined
                                    : Icons.inventory_2_outlined,
                                size: 14,
                                color: accentColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                "Sumber: ${lastRestoreInfo!['source']}",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.1),
                            border: Border.all(
                              color: Colors.green[700]!,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "RESTORE AKTIF",
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: Colors.green[800],
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Terakhir Kali Di-restore:',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                        children: [
                          TextSpan(
                            text: datePart,
                            style: TextStyle(color: Colors.teal[800]),
                          ),
                          if (timePart.isNotEmpty) ...[
                            const TextSpan(text: '  '),
                            TextSpan(
                              text: timePart,
                              style: TextStyle(color: Colors.deepOrange[700]),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      height: 1,
                      color: accentColor.withValues(alpha: 0.15),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.file_present_rounded,
                          color: Colors.indigo[600],
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: RichText(
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: const TextStyle(fontSize: 11),
                              children: [
                                TextSpan(
                                  text: 'Berkas: ',
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                TextSpan(
                                  text: lastRestoreInfo!['file'] ?? '',
                                  style: TextStyle(
                                    color: Colors.indigo[700],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
