// lib/features/myserver/data/services/my_server_service.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mime/mime.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import '../../../../core/services/storage_service.dart';
import '../../../../features/documents/data/models/document_model.dart';
import '../../../../features/documents/data/services/document_file_service.dart';
import '../../models/my_server_config.dart';

class MyServerService extends ChangeNotifier {
  static final MyServerService _instance = MyServerService._internal();
  factory MyServerService() => _instance;
  MyServerService._internal() {
    if (!kIsWeb && Platform.isAndroid) {
      _foregroundChannel.setMethodCallHandler((call) async {
        if (call.method == 'onStopServerFromNotification') {
          await stopServer();
          await saveConfig(_config.copyWith(isEnabled: false));
        }
      });
    }
  }

  static const MethodChannel _foregroundChannel =
      MethodChannel('com.rikalg22.mytasks/my_server_foreground');

  static const String _prefEnabled = 'myserver_enabled';
  static const String _prefPort = 'myserver_port';
  static const String _prefPassword = 'myserver_password';

  HttpServer? _server;
  MyServerConfig _config = const MyServerConfig();
  String _localIp = '';
  String? _lastError;

  MyServerConfig get config => _config;
  bool get isRunning => _server != null;
  String get localIp => _localIp;
  String? get lastError => _lastError;

  String get serverUrl =>
      isRunning ? 'http://$_localIp:${_config.port}' : '';

  // =========================================================================
  // === KONFIGURASI (Load / Save) ===
  // =========================================================================

  Future<void> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    _config = MyServerConfig(
      isEnabled: prefs.getBool(_prefEnabled) ?? false,
      port: prefs.getInt(_prefPort) ?? 8080,
      password: prefs.getString(_prefPassword) ?? '',
    );
    notifyListeners();
  }

  Future<void> saveConfig(MyServerConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabled, config.isEnabled);
    await prefs.setInt(_prefPort, config.port);
    await prefs.setString(_prefPassword, config.password);
    _config = config;
    notifyListeners();
  }

  // =========================================================================
  // === SERVER START / STOP ===
  // =========================================================================

  Future<bool> startServer() async {
    if (_server != null) return true;
    _lastError = null;

    if (_config.password.trim().isEmpty) {
      _lastError = 'Password tidak boleh kosong sebelum mengaktifkan server.';
      notifyListeners();
      return false;
    }

    try {
      _localIp = await _getLocalIpAddress();

      final handler = const Pipeline()
          .addMiddleware(_authMiddleware())
          .addMiddleware(logRequests())
          .addHandler(_router);

      _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, _config.port);
      _server!.autoCompress = true;

      await _startAndroidForegroundService();

      debugPrint('[MyServer] Berjalan di http://$_localIp:${_config.port}');
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = 'Gagal menjalankan server: $e\nCoba ganti port atau restart aplikasi.';
      _server = null;
      notifyListeners();
      return false;
    }
  }

  Future<void> stopServer() async {
    await _stopAndroidForegroundService();
    if (_server != null) {
      await _server!.close(force: true);
      _server = null;
      debugPrint('[MyServer] Server dihentikan.');
      notifyListeners();
    }
  }

  Future<void> _startAndroidForegroundService() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _foregroundChannel.invokeMethod('startForegroundService', {
        'ip': _localIp,
        'port': _config.port,
        'hasPassword': _config.password.trim().isNotEmpty,
      });
    } catch (e) {
      debugPrint('[MyServer] Gagal memulai foreground service: $e');
    }
  }

  Future<void> _stopAndroidForegroundService() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _foregroundChannel.invokeMethod('stopForegroundService');
    } catch (e) {
      debugPrint('[MyServer] Gagal menghentikan foreground service: $e');
    }
  }

  // =========================================================================
  // === MIDDLEWARE AUTH ===
  // =========================================================================

  Middleware _authMiddleware() {
    return (Handler innerHandler) {
      return (Request request) async {
        // Izinkan request OPTIONS (preflight)
        if (request.method == 'OPTIONS') return innerHandler(request);

        final queryPw = request.url.queryParameters['password'];
        final headerAuth = request.headers['authorization'];
        String? providedPw;

        if (queryPw != null) {
          providedPw = queryPw;
        } else if (headerAuth != null && headerAuth.startsWith('Bearer ')) {
          providedPw = headerAuth.substring(7);
        }

        if (providedPw == null || providedPw != _config.password) {
          return Response(
            401,
            body: jsonEncode({'error': 'Unauthorized. Sertakan ?password=<PASSWORD> pada URL.'}),
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Access-Control-Allow-Origin': '*',
              'Access-Control-Allow-Methods': 'GET, OPTIONS',
            },
          );
        }

        return innerHandler(request);
      };
    };
  }

  // =========================================================================
  // === ROUTER ===
  // =========================================================================

  Future<Response> _router(Request request) async {
    final path = request.url.path;
    final pw = request.url.queryParameters['password'] ?? '';

    final corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
    };

    // Root — Web UI HTML
    if (path == '' || path == '/') {
      return _htmlResponse(_buildRootHtml(pw), corsHeaders);
    }

    // /api/groups — daftar semua grup
    if (path == 'api/groups') {
      return _handleGetGroups(corsHeaders);
    }

    // /api/groups/:id — detail grup
    final groupMatch = RegExp(r'^api/groups/([^/]+)$').firstMatch(path);
    if (groupMatch != null) {
      return _handleGetGroupDetail(groupMatch.group(1)!, corsHeaders);
    }

    // /api/groups/:id/items/:itemId — konten item
    final itemMatch = RegExp(r'^api/groups/([^/]+)/items/([^/]+)$').firstMatch(path);
    if (itemMatch != null) {
      return _handleGetItem(itemMatch.group(1)!, itemMatch.group(2)!, corsHeaders);
    }

    // /api/groups/:id/folders/:folderId — isi folder
    final folderMatch = RegExp(r'^api/groups/([^/]+)/folders/([^/]+)$').firstMatch(path);
    if (folderMatch != null) {
      return _handleGetFolder(folderMatch.group(1)!, folderMatch.group(2)!, corsHeaders);
    }

    // /browse/:id/file?path=... — unduh/buka berkas fisik
    final browseFileMatch = RegExp(r'^browse/([^/]+)/file$').firstMatch(path);
    if (browseFileMatch != null) {
      final relPath = request.url.queryParameters['path'] ?? '';
      return _handleServeFile(browseFileMatch.group(1)!, relPath, corsHeaders);
    }

    // /api/groups/:id/browse — HTML browser
    final browseGroupMatch = RegExp(r'^browse/([^/]+)$').firstMatch(path);
    if (browseGroupMatch != null) {
      return _htmlBrowseGroup(browseGroupMatch.group(1)!, pw, corsHeaders);
    }

    final browseFolderMatch = RegExp(r'^browse/([^/]+)/folder/([^/]+)$').firstMatch(path);
    if (browseFolderMatch != null) {
      return _htmlBrowseFolder(browseFolderMatch.group(1)!, browseFolderMatch.group(2)!, pw, corsHeaders);
    }

    final browseItemMatch = RegExp(r'^browse/([^/]+)/item/([^/]+)$').firstMatch(path);
    if (browseItemMatch != null) {
      return _htmlBrowseItem(browseItemMatch.group(1)!, browseItemMatch.group(2)!, pw, corsHeaders);
    }

    return Response.notFound(
      jsonEncode({'error': 'Endpoint tidak ditemukan: /$path'}),
      headers: {'Content-Type': 'application/json; charset=utf-8', ...corsHeaders},
    );
  }

  // =========================================================================
  // === API HANDLERS ===
  // =========================================================================

  Future<Response> _handleGetGroups(Map<String, String> corsHeaders) async {
    try {
      final storageService = StorageService();
      final baseDir = await storageService.getBaseDirSetting();
      final groupFiles = await storageService.getAllDocumentGroups(baseDir);

      final groups = <Map<String, dynamic>>[];
      for (final file in groupFiles) {
        try {
          final raw = await file.readAsString();
          final json = jsonDecode(raw) as Map<String, dynamic>;
          final group = DocumentGroup.fromJson(json);
          if (!group.isHidden) {
            groups.add({
              'id': group.id,
              'name': group.groupName,
              'icon': group.icon,
              'section': group.sectionCategory,
            });
          }
        } catch (_) {}
      }

      return _jsonResponse({'groups': groups}, corsHeaders);
    } catch (e) {
      return _errorResponse('Gagal membaca grup dokumen: $e', 500, corsHeaders);
    }
  }

  Future<Response> _handleGetGroupDetail(String groupId, Map<String, String> corsHeaders) async {
    final group = await _loadGroup(groupId);
    if (group == null) return _errorResponse('Grup tidak ditemukan.', 404, corsHeaders);

    final rootFolders = group.folders.where((f) => f.parentId == null).toList();
    final allSections = group.allList;
    final rootItems = allSections.expand((s) => s.items).where((i) => !i.isHidden).toList();
    final files = await _listPhysicalFiles(groupId);

    return _jsonResponse({
      'id': group.id,
      'name': group.groupName,
      'icon': group.icon,
      'section': group.sectionCategory,
      'folders': rootFolders.map((f) => {'id': f.id, 'name': f.name, 'icon': f.icon}).toList(),
      'files': files.map((f) {
        final name = f.uri.pathSegments.where((s) => s.isNotEmpty).last;
        return {'name': name, 'path': name};
      }).toList(),
      'items': rootItems.map((i) => {'id': i.id, 'title': i.title, 'lastModified': i.lastModified}).toList(),
    }, corsHeaders);
  }

  Future<Response> _handleGetFolder(String groupId, String folderId, Map<String, String> corsHeaders) async {
    final group = await _loadGroup(groupId);
    if (group == null) return _errorResponse('Grup tidak ditemukan.', 404, corsHeaders);

    final folder = group.folders.firstWhere((f) => f.id == folderId, orElse: () => DocumentFolder(id: '', name: ''));
    if (folder.id.isEmpty) return _errorResponse('Folder tidak ditemukan.', 404, corsHeaders);

    final subFolders = group.folders.where((f) => f.parentId == folderId).toList();
    final items = group.allList.expand((s) => s.items).where((i) => !i.isHidden).toList();
    final relPath = _folderRelativePath(group, folderId);
    final files = await _listPhysicalFiles(groupId, relativePath: relPath);

    return _jsonResponse({
      'folderId': folderId,
      'folderName': folder.name,
      'subFolders': subFolders.map((f) => {'id': f.id, 'name': f.name, 'icon': f.icon}).toList(),
      'files': files.map((f) {
        final name = f.uri.pathSegments.where((s) => s.isNotEmpty).last;
        final fullRel = relPath.isEmpty ? name : '$relPath/$name';
        return {'name': name, 'path': fullRel};
      }).toList(),
      'items': items.map((i) => {'id': i.id, 'title': i.title, 'lastModified': i.lastModified}).toList(),
    }, corsHeaders);
  }

  Future<Response> _handleGetItem(String groupId, String itemId, Map<String, String> corsHeaders) async {
    final group = await _loadGroup(groupId);
    if (group == null) return _errorResponse('Grup tidak ditemukan.', 404, corsHeaders);

    DocumentItem? item;
    for (final section in group.allList) {
      for (final i in section.items) {
        if (i.id == itemId) {
          item = i;
          break;
        }
      }
      if (item != null) break;
    }

    if (item == null) return _errorResponse('Item tidak ditemukan.', 404, corsHeaders);

    return _jsonResponse({
      'id': item.id,
      'title': item.title,
      'content': item.content,
      'lastModified': item.lastModified,
    }, corsHeaders);
  }

  // =========================================================================
  // === HTML BROWSER ===
  // =========================================================================

  Future<Response> _htmlBrowseGroup(String groupId, String pw, Map<String, String> corsHeaders) async {
    final group = await _loadGroup(groupId);
    if (group == null) return Response.notFound('Grup tidak ditemukan');

    final rootFolders = group.folders.where((f) => f.parentId == null).toList();
    final allItems = group.allList.expand((s) => s.items).where((i) => !i.isHidden).toList();
    final files = await _listPhysicalFiles(groupId);

    final folderLinks = rootFolders.map((f) =>
      '<li>📁 <a href="/browse/$groupId/folder/${f.id}?password=$pw">${_esc(f.name)}</a></li>'
    ).join('\n');

    final fileLinks = files.map((f) {
      final name = f.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final encodedPath = Uri.encodeQueryComponent(name);
      return '<li>📄 <a href="/browse/$groupId/file?path=$encodedPath&password=$pw">${_esc(name)}</a></li>';
    }).join('\n');

    final itemLinks = allItems.map((i) =>
      '<li>📄 <a href="/browse/$groupId/item/${i.id}?password=$pw">${_esc(i.title)}</a>'
      '<span class="meta">${i.lastModified.substring(0, 10)}</span></li>'
    ).join('\n');

    final html = _htmlTemplate(
      title: '${group.icon} ${group.groupName}',
      breadcrumb: '<a href="/?password=$pw">🏠 Beranda</a> › ${_esc(group.groupName)}',
      body: '''
        ${rootFolders.isNotEmpty ? '<ul class="list">$folderLinks</ul>' : ''}
        ${files.isNotEmpty ? '<ul class="list">$fileLinks</ul>' : ''}
        ${allItems.isNotEmpty ? '<h3>📄 Dokumen</h3><ul class="list">$itemLinks</ul>' : ''}
        ${rootFolders.isEmpty && files.isEmpty && allItems.isEmpty ? '<p class="empty">Grup ini masih kosong.</p>' : ''}
      ''',
    );
    return _htmlResponse(html, corsHeaders);
  }

  Future<Response> _htmlBrowseFolder(String groupId, String folderId, String pw, Map<String, String> corsHeaders) async {
    final group = await _loadGroup(groupId);
    if (group == null) return Response.notFound('Grup tidak ditemukan');

    final folder = group.folders.firstWhere((f) => f.id == folderId, orElse: () => DocumentFolder(id: '', name: ''));
    if (folder.id.isEmpty) return Response.notFound('Folder tidak ditemukan');

    final subFolders = group.folders.where((f) => f.parentId == folderId).toList();
    final items = group.allList.expand((s) => s.items).where((i) => !i.isHidden).toList();
    final relPath = _folderRelativePath(group, folderId);
    final files = await _listPhysicalFiles(groupId, relativePath: relPath);

    final folderLinks = subFolders.map((f) =>
      '<li>📁 <a href="/browse/$groupId/folder/${f.id}?password=$pw">${_esc(f.name)}</a></li>'
    ).join('\n');

    final fileLinks = files.map((f) {
      final name = f.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final fullRel = relPath.isEmpty ? name : '$relPath/$name';
      final encodedPath = Uri.encodeQueryComponent(fullRel);
      return '<li>📄 <a href="/browse/$groupId/file?path=$encodedPath&password=$pw">${_esc(name)}</a></li>';
    }).join('\n');

    final itemLinks = items.map((i) =>
      '<li>📄 <a href="/browse/$groupId/item/${i.id}?password=$pw">${_esc(i.title)}</a>'
      '<span class="meta">${i.lastModified.substring(0, 10)}</span></li>'
    ).join('\n');

    final html = _htmlTemplate(
      title: '${folder.icon} ${folder.name}',
      breadcrumb: '<a href="/?password=$pw">🏠</a> › <a href="/browse/$groupId?password=$pw">${_esc(group.groupName)}</a> › ${_esc(folder.name)}',
      body: '''
        ${subFolders.isNotEmpty ? '<h3>📁 Sub-Folder</h3><ul class="list">$folderLinks</ul>' : ''}
        ${files.isNotEmpty ? '<h3>📎 Berkas</h3><ul class="list">$fileLinks</ul>' : ''}
        ${items.isNotEmpty ? '<h3>📄 Dokumen</h3><ul class="list">$itemLinks</ul>' : ''}
        ${subFolders.isEmpty && files.isEmpty && items.isEmpty ? '<p class="empty">Folder ini masih kosong.</p>' : ''}
      ''',
    );
    return _htmlResponse(html, corsHeaders);
  }

  Future<Response> _htmlBrowseItem(String groupId, String itemId, String pw, Map<String, String> corsHeaders) async {
    final group = await _loadGroup(groupId);
    if (group == null) return Response.notFound('Grup tidak ditemukan');

    DocumentItem? item;
    for (final section in group.allList) {
      for (final i in section.items) {
        if (i.id == itemId) { item = i; break; }
      }
      if (item != null) break;
    }
    if (item == null) return Response.notFound('Item tidak ditemukan');

    final contentHtml = _esc(item.content).replaceAll('\n', '<br>');
    final html = _htmlTemplate(
      title: '📄 ${item.title}',
      breadcrumb: '<a href="/?password=$pw">🏠</a> › <a href="/browse/$groupId?password=$pw">${_esc(group.groupName)}</a> › ${_esc(item.title)}',
      body: '''
        <div class="meta-box">
          <span>Terakhir diubah: ${item.lastModified.substring(0, 10)}</span>
        </div>
        <div class="content-box">$contentHtml</div>
      ''',
    );
    return _htmlResponse(html, corsHeaders);
  }

  // =========================================================================
  // === HTML ROOT PAGE ===
  // =========================================================================

  String _buildRootHtml(String pw) {
    return _htmlTemplate(
      title: '📂 MyDocuments — Rutinitasku',
      breadcrumb: '🏠 Beranda',
      body: '''
        <p class="subtitle">Daftar grup dokumen Anda. Klik untuk menjelajahi isinya.</p>
        <div id="groups-loading">⏳ Memuat daftar grup...</div>
        <ul class="list" id="groups-list"></ul>
        <script>
          fetch('/api/groups?password=$pw')
            .then(r => r.json())
            .then(data => {
              document.getElementById('groups-loading').style.display = 'none';
              const ul = document.getElementById('groups-list');
              if (!data.groups || data.groups.length === 0) {
                ul.innerHTML = '<li class="empty">Belum ada grup dokumen.</li>';
                return;
              }
              data.groups.forEach(g => {
                const li = document.createElement('li');
                li.innerHTML = g.icon + ' <a href="/browse/' + g.id + '?password=$pw">' + g.name + '</a>'
                  + '<span class="badge">' + g.section + '</span>';
                ul.appendChild(li);
              });
            })
            .catch(e => {
              document.getElementById('groups-loading').textContent = '❌ Gagal memuat: ' + e;
            });
        </script>
      ''',
    );
  }

  // =========================================================================
  // === HTML TEMPLATE ===
  // =========================================================================

  String _htmlTemplate({required String title, required String breadcrumb, required String body}) {
    return '''<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>$title</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
           background: #f0f4f8; color: #2d3748; min-height: 100vh; }
    .header { background: linear-gradient(135deg, #00897b, #00695c);
              color: white; padding: 16px 24px; box-shadow: 0 2px 8px rgba(0,0,0,.2); }
    .header h1 { font-size: 1.3rem; font-weight: 700; }
    .header .app-name { font-size: .75rem; opacity: .8; margin-top: 2px; }
    .breadcrumb { font-size: .8rem; padding: 10px 24px; background: #e8f5e9;
                  border-bottom: 1px solid #c8e6c9; color: #2e7d32; }
    .breadcrumb a { color: #1b5e20; text-decoration: none; font-weight: 600; }
    .breadcrumb a:hover { text-decoration: underline; }
    .container { max-width: 860px; margin: 24px auto; padding: 0 16px; }
    .card { background: white; border-radius: 12px; box-shadow: 0 1px 4px rgba(0,0,0,.1);
            padding: 20px; margin-bottom: 16px; }
    h3 { font-size: .9rem; color: #546e7a; text-transform: uppercase;
         letter-spacing: .05em; margin-bottom: 8px; border-bottom: 1px solid #eceff1;
         padding-bottom: 6px; }
    ul.list { list-style: none; }
    ul.list li { padding: 10px 12px; border-bottom: 1px solid #f5f5f5;
                 display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
    ul.list li:last-child { border-bottom: none; }
    ul.list li a { color: #00695c; text-decoration: none; font-weight: 500; font-size: .95rem; flex: 1; }
    ul.list li a:hover { text-decoration: underline; }
    .badge { background: #e0f2f1; color: #00695c; font-size: .7rem; padding: 2px 8px;
             border-radius: 20px; font-weight: 600; }
    .meta { color: #9e9e9e; font-size: .75rem; margin-left: auto; }
    .meta-box { background: #f5f5f5; border-radius: 8px; padding: 10px 14px;
                font-size: .8rem; color: #757575; margin-bottom: 14px; }
    .content-box { background: #fafafa; border: 1px solid #e0e0e0; border-radius: 8px;
                   padding: 16px; font-size: .9rem; line-height: 1.7; white-space: pre-wrap;
                   word-break: break-word; min-height: 80px; }
    .empty { color: #9e9e9e; font-style: italic; padding: 16px 0; }
    .subtitle { color: #546e7a; font-size: .9rem; margin-bottom: 16px; }
    footer { text-align: center; color: #bdbdbd; font-size: .75rem; padding: 24px; }
  </style>
</head>
<body>
  <div class="header">
    <div class="app-name">Rutinitasku — MyServer</div>
    <h1>$title</h1>
  </div>
  <div class="breadcrumb">$breadcrumb</div>
  <div class="container">
    <div class="card">$body</div>
  </div>
  <footer>MyServer — Rutinitasku &bull; Read-Only Access</footer>
</body>
</html>''';
  }

  // =========================================================================
  // === HELPERS ===
  // =========================================================================

  Future<DocumentGroup?> _loadGroup(String groupId) async {
    try {
      final storageService = StorageService();
      final baseDir = await storageService.getBaseDirSetting();
      final file = await storageService.getSpecificDocumentGroupFile(baseDir, groupId);
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return DocumentGroup.fromJson(json);
    } catch (e) {
      debugPrint('[MyServer] Error loading group $groupId: $e');
      return null;
    }
  }

  Response _jsonResponse(Map<String, dynamic> body, Map<String, String> corsHeaders) {
    return Response.ok(
      jsonEncode(body),
      headers: {'Content-Type': 'application/json; charset=utf-8', ...corsHeaders},
    );
  }

  Response _htmlResponse(String html, Map<String, String> corsHeaders) {
    return Response.ok(
      html,
      headers: {'Content-Type': 'text/html; charset=utf-8', ...corsHeaders},
    );
  }

  Response _errorResponse(String message, int status, Map<String, String> corsHeaders) {
    return Response(
      status,
      body: jsonEncode({'error': message}),
      headers: {'Content-Type': 'application/json; charset=utf-8', ...corsHeaders},
    );
  }

  String _esc(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
  }

  String _folderRelativePath(DocumentGroup group, String folderId) {
    final byId = {for (final f in group.folders) f.id: f};
    final segments = <String>[];
    String? currentId = folderId;
    final visited = <String>{};
    while (currentId != null && currentId.isNotEmpty) {
      if (!visited.add(currentId)) break;
      final folder = byId[currentId];
      if (folder == null) break;
      segments.add(folder.name);
      currentId = folder.parentId;
    }
    return segments.reversed.join('/');
  }

  Future<List<File>> _listPhysicalFiles(
    String groupId, {
    String relativePath = '',
  }) async {
    try {
      final baseDir = await StorageService().getBaseDirSetting();
      final fileService = DocumentFileService(baseDir: baseDir);
      final groupDir = fileService.groupDirectory(groupId);
      final dir = relativePath.trim().isEmpty
          ? groupDir
          : Directory('${groupDir.path}/$relativePath');
      if (!await dir.exists()) return [];
      final result = await fileService.listDirectory(
        groupId,
        relativePath: relativePath,
      );
      return result.files;
    } catch (_) {
      return [];
    }
  }

  Future<Response> _handleServeFile(
    String groupId,
    String relativePath,
    Map<String, String> corsHeaders,
  ) async {
    final segments = relativePath.replaceAll('\\', '/').split('/');
    if (relativePath.isEmpty || segments.any((s) => s == '..')) {
      return _errorResponse('Path berkas tidak valid.', 400, corsHeaders);
    }

    try {
      final baseDir = await StorageService().getBaseDirSetting();
      final fileService = DocumentFileService(baseDir: baseDir);
      final groupDir = fileService.groupDirectory(groupId);
      final targetFile = File('${groupDir.path}/$relativePath');

      final resolvedGroup = groupDir.resolveSymbolicLinksSync();
      if (!await targetFile.exists()) {
        return _errorResponse('Berkas tidak ditemukan.', 404, corsHeaders);
      }
      final resolvedTarget = targetFile.resolveSymbolicLinksSync();
      if (!resolvedTarget.startsWith(resolvedGroup)) {
        return _errorResponse('Akses berkas ditolak.', 403, corsHeaders);
      }

      final bytes = await targetFile.readAsBytes();
      final mimeType = lookupMimeType(targetFile.path) ?? 'application/octet-stream';
      final fileName = targetFile.uri.pathSegments.where((s) => s.isNotEmpty).last;

      return Response.ok(
        bytes,
        headers: {
          ...corsHeaders,
          'Content-Type': mimeType,
          'Content-Disposition': 'inline; filename="$fileName"',
        },
      );
    } catch (e) {
      return _errorResponse('Gagal membaca berkas: $e', 500, corsHeaders);
    }
  }

  Future<String> _getLocalIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.address.isNotEmpty) return address.address;
        }
      }
    } catch (e) {
      debugPrint('[MyServer] Gagal mendapatkan IP: $e');
    }
    return '127.0.0.1';
  }
}
