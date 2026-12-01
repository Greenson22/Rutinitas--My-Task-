// lib/features/myserver/presentation/screens/my_server_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/assistive_ball_service.dart';
import '../../data/services/my_server_service.dart';
import '../../models/my_server_config.dart';

class MyServerScreen extends StatefulWidget {
  const MyServerScreen({super.key});

  @override
  State<MyServerScreen> createState() => _MyServerScreenState();
}

class _MyServerScreenState extends State<MyServerScreen> {
  final MyServerService _service = MyServerService();

  final _portController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
    _initConfig();

    // Daftarkan halaman ini ke AssistiveBall agar bisa di-pin dan di-teleport
    WidgetsBinding.instance.addPostFrameCallback((_) {
      const pageItem = PinnedPageItem(
        id: 'myserver_screen',
        title: 'MyServer',
        subtitle: 'Pengaturan & Akses MyDocuments',
        routeType: 'myserver',
      );
      AssistiveBallService.instance.setCurrentPage(pageItem);
      AssistiveBallService.instance.registerRouteBuilder(
        'myserver',
        (_) => (_) => const MyServerScreen(),
      );
    });
  }

  Future<void> _initConfig() async {
    await _service.loadConfig();
    _portController.text = _service.config.port.toString();
    _passwordController.text = _service.config.password;
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    _portController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleServer() async {
    final pw = _passwordController.text.trim();
    final portText = _portController.text.trim();
    final port = int.tryParse(portText);

    if (port == null || port < 1024 || port > 65535) {
      _showSnackBar('Port tidak valid. Gunakan angka antara 1024 – 65535.', Colors.red);
      return;
    }

    if (pw.isEmpty) {
      _showSnackBar('Password wajib diisi sebelum mengaktifkan server.', Colors.red);
      return;
    }

    setState(() => _isLoading = true);

    final newConfig = MyServerConfig(
      isEnabled: !_service.isRunning,
      port: port,
      password: pw,
    );
    await _service.saveConfig(newConfig);

    if (_service.isRunning) {
      await _service.stopServer();
      _showSnackBar('MyServer dihentikan.', Colors.blueGrey);
    } else {
      final success = await _service.startServer();
      if (success) {
        _showSnackBar('MyServer berjalan di port $port 🚀', Colors.teal);
      } else {
        _showSnackBar(_service.lastError ?? 'Gagal menjalankan server.', Colors.red);
      }
    }

    setState(() => _isLoading = false);
  }

  void _copyUrl() {
    final url = '${_service.serverUrl}/?password=${_passwordController.text.trim()}';
    Clipboard.setData(ClipboardData(text: url));
    _showSnackBar('URL disalin ke clipboard!', Colors.teal);
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  // =========================================================================
  // === BUILD ===
  // =========================================================================

  @override
  Widget build(BuildContext context) {
    final isRunning = _service.isRunning;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        title: const Text(
          'MyServer',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF00695C),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _StatusBadge(isRunning: isRunning),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Header Card ---
            _buildHeaderCard(isRunning),
            const SizedBox(height: 16),

            // --- URL Akses (jika running) ---
            if (isRunning) ...[
              _buildUrlCard(),
              const SizedBox(height: 16),
            ],

            // --- Konfigurasi ---
            _buildConfigCard(isRunning),
            const SizedBox(height: 16),

            // --- Tombol Aktifkan / Matikan ---
            _buildToggleButton(isRunning),
            const SizedBox(height: 16),

            // --- Error ---
            if (_service.lastError != null) _buildErrorCard(),
            if (_service.lastError != null) const SizedBox(height: 16),

            // --- Panduan Penggunaan ---
            _buildGuideCard(),
            const SizedBox(height: 16),

            // --- Peringatan Keamanan ---
            _buildWarningCard(),
            const SizedBox(height: 16),

            // --- Daftar Endpoint ---
            _buildEndpointsCard(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildEndpointsCard() {
    const endpoints = [
      ('GET /', 'Halaman beranda Web UI (daftar grup dokumen)'),
      ('GET /browse/:id', 'Web UI daftar folder root & dokumen dalam grup'),
      ('GET /browse/:id/folder/:fid', 'Web UI sub-folder & dokumen dalam folder'),
      ('GET /browse/:id/item/:iid', 'Web UI konten penuh dokumen'),
      ('GET /api/groups', 'REST API daftar semua grup dokumen (JSON)'),
      ('GET /api/groups/:id', 'REST API detail grup, folder root & daftar item'),
      ('GET /api/groups/:id/folders/:fid', 'REST API sub-folder & item dalam folder'),
      ('GET /api/groups/:id/items/:iid', 'REST API konten teks penuh dokumen'),
    ];

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.api_rounded, color: Colors.teal.shade700, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Daftar Endpoint',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Salin Daftar Endpoint',
                  icon: Icon(Icons.copy_rounded, size: 18, color: Colors.teal.shade700),
                  onPressed: () {
                    final buffer = StringBuffer()
                      ..writeln('Daftar Endpoint MyServer')
                      ..writeln('Auth: ?password=<PASSWORD> atau header Authorization: Bearer <PASSWORD>')
                      ..writeln();
                    for (final ep in endpoints) {
                      buffer.writeln('${ep.$1} — ${ep.$2}');
                    }
                    Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Daftar endpoint disalin ke clipboard.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Semua endpoint memerlukan ?password=<PASSWORD> atau header Authorization: Bearer <PASSWORD>.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            ...endpoints.map(
              (ep) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        ep.$1,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.teal.shade800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ep.$2,
                      style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // === WIDGETS ===
  // =========================================================================

  Widget _buildHeaderCard(bool isRunning) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isRunning
              ? [const Color(0xFF00897B), const Color(0xFF00695C)]
              : [const Color(0xFF546E7A), const Color(0xFF37474F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: (isRunning ? Colors.teal : Colors.blueGrey).withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isRunning ? Icons.dns_rounded : Icons.dns_outlined,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MyServer',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isRunning
                      ? 'Server HTTP sedang berjalan.\nMyDocuments dapat diakses dari jaringan lokal.'
                      : 'Server tidak aktif.\nAktifkan untuk mengakses MyDocuments dari browser.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUrlCard() {
    final url = '${_service.serverUrl}/?password=${_passwordController.text.trim()}';
    return _SectionCard(
      icon: Icons.link_rounded,
      iconColor: Colors.teal,
      title: 'URL Akses',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buka URL ini dari browser di perangkat lain dalam jaringan yang sama:',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2F1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF80CBC4)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    url,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFF004D40),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18, color: Color(0xFF00695C)),
                  onPressed: _copyUrl,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.info_outline, size: 14, color: Colors.blueGrey),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'IP lokal terdeteksi: ${_service.localIp}',
                  style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConfigCard(bool isRunning) {
    return _SectionCard(
      icon: Icons.settings_rounded,
      iconColor: Colors.indigo,
      title: 'Konfigurasi Server',
      child: Column(
        children: [
          TextField(
            controller: _portController,
            enabled: !isRunning,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Port',
              hintText: 'Default: 8080',
              prefixIcon: const Icon(Icons.settings_ethernet_rounded, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              isDense: true,
              filled: !isRunning,
              fillColor: isRunning ? Colors.grey.shade100 : null,
              helperText: 'Gunakan port 1024–65535. Default: 8080',
              helperStyle: const TextStyle(fontSize: 11),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passwordController,
            enabled: !isRunning,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Password Akses',
              hintText: 'Wajib diisi',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              isDense: true,
              filled: !isRunning,
              fillColor: isRunning ? Colors.grey.shade100 : null,
              helperText: 'Diperlukan untuk mengakses server dari browser.',
              helperStyle: const TextStyle(fontSize: 11),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          if (isRunning) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: Colors.orange),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Konfigurasi dikunci saat server sedang berjalan. Matikan server untuk mengubah.',
                      style: TextStyle(fontSize: 11, color: Colors.orange),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleButton(bool isRunning) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _toggleServer,
        icon: _isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Icon(isRunning ? Icons.stop_rounded : Icons.play_arrow_rounded),
        label: Text(
          _isLoading
              ? 'Memproses...'
              : (isRunning ? 'Matikan Server' : 'Aktifkan Server'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: isRunning ? Colors.red.shade600 : const Color(0xFF00897B),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _service.lastError ?? '',
              style: TextStyle(fontSize: 12, color: Colors.red.shade800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideCard() {
    return _SectionCard(
      icon: Icons.menu_book_rounded,
      iconColor: Colors.deepPurple,
      title: 'Panduan Penggunaan',
      child: Column(
        children: [
          _GuideStep(
            step: '1',
            color: const Color(0xFF7B1FA2),
            title: 'Atur Port & Password',
            desc: 'Masukkan port yang diinginkan (default 8080) dan buat password yang kuat. '
                'Password ini wajib disertakan setiap kali membuka URL server.',
          ),
          _GuideStep(
            step: '2',
            color: const Color(0xFF00695C),
            title: 'Aktifkan Server',
            desc: 'Ketuk tombol "Aktifkan Server". Server akan berjalan di background '
                'selama aplikasi terbuka.',
          ),
          _GuideStep(
            step: '3',
            color: const Color(0xFF1565C0),
            title: 'Salin URL & Buka di Browser',
            desc: 'Salin URL yang muncul dan buka dari browser di perangkat lain '
                '(PC, laptop, tablet) yang terhubung ke Wi-Fi yang sama.',
          ),
          _GuideStep(
            step: '4',
            color: const Color(0xFFE65100),
            title: 'Jelajahi Dokumen',
            desc: 'Browser akan menampilkan daftar grup MyDocuments. '
                'Klik grup untuk menjelajahi folder dan dokumen di dalamnya.',
          ),
          _GuideStep(
            step: '5',
            color: const Color(0xFF37474F),
            title: 'Matikan Saat Selesai',
            desc: 'Ketuk "Matikan Server" setelah selesai untuk menghemat sumber daya '
                'dan mencegah akses tidak sah.',
            isLast: true,
          ),
          const Divider(height: 20),
          const _InfoRow(
            icon: Icons.api_rounded,
            color: Colors.indigo,
            text: 'API JSON tersedia di /api/groups untuk integrasi dengan aplikasi lain.',
          ),
          const SizedBox(height: 6),
          const _InfoRow(
            icon: Icons.lock_clock,
            color: Colors.teal,
            text: 'Server otomatis mati jika aplikasi ditutup. Tidak ada koneksi persisten.',
          ),
          const SizedBox(height: 6),
          const _InfoRow(
            icon: Icons.block,
            color: Colors.red,
            text: 'Akses bersifat read-only. Tidak ada modifikasi data yang diizinkan.',
          ),
        ],
      ),
    );
  }

  Widget _buildWarningCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800, size: 20),
              const SizedBox(width: 8),
              Text(
                'Peringatan Keamanan',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.amber.shade900,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _WarningRow(
            text: 'Hanya gunakan di jaringan Wi-Fi pribadi yang terpercaya (rumah, kantor).',
            color: Colors.amber.shade800,
          ),
          _WarningRow(
            text: 'Jangan aktifkan di hotspot umum atau jaringan publik tanpa VPN.',
            color: Colors.amber.shade800,
          ),
          _WarningRow(
            text: 'Password dikirim dalam format teks biasa (HTTP, bukan HTTPS).',
            color: Colors.orange.shade800,
          ),
          _WarningRow(
            text: 'Gunakan password yang kuat dan unik untuk MyServer.',
            color: Colors.orange.shade800,
          ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.phone_android, size: 14, color: Colors.blue),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Di Android, pastikan "Jangan Tidur" diaktifkan dan aplikasi tidak di-background terlalu lama agar server tetap berjalan.',
                      style: TextStyle(fontSize: 11, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// === HELPER WIDGETS ===
// =============================================================================

class _StatusBadge extends StatelessWidget {
  final bool isRunning;
  const _StatusBadge({required this.isRunning});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isRunning ? Colors.green.shade600 : Colors.blueGrey.shade600,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isRunning ? Icons.circle : Icons.circle_outlined,
            size: 8,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Text(
            isRunning ? 'Berjalan' : 'Mati',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  final String step;
  final Color color;
  final String title;
  final String desc;
  final bool isLast;

  const _GuideStep({
    required this.step,
    required this.color,
    required this.title,
    required this.desc,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    step,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 20,
                  color: color.withValues(alpha: 0.3),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _InfoRow({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.4)),
        ),
      ],
    );
  }
}

class _WarningRow extends StatelessWidget {
  final String text;
  final Color color;
  const _WarningRow({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.arrow_right, size: 16, color: color),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, color: color, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
