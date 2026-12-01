import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rutinitasku/core/services/storage_service.dart';
import 'package:rutinitasku/features/documents/data/models/document_model.dart';
import 'package:rutinitasku/features/myserver/data/services/my_server_service.dart';
import 'package:rutinitasku/features/myserver/models/my_server_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<int> _getUnusedPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

Future<Map<String, dynamic>> _getHtml(int port, String path, String password) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('http://127.0.0.1:$port$path?password=$password');
    final request = await client.getUrl(uri);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return {
      'statusCode': response.statusCode,
      'contentType': response.headers.contentType?.mimeType,
      'body': body,
    };
  } finally {
    client.close(force: false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('06: Web UI HTML — Navigasi Browser', () {
    late MyServerService service;
    late Directory tempDir;
    late Directory docsDir;
    late int port;
    const validPassword = 'secret';

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('myserver_web_ui_test_');
      await StorageService().saveBaseDirSetting(tempDir.path);
      docsDir = await StorageService().getDocumentsDir(tempDir.path);

      final group = DocumentGroup(
        id: 'g1',
        groupName: 'Work Docs',
        icon: 'work',
        sectionCategory: 'Office',
        folders: [
          DocumentFolder(id: 'f1', name: 'Projects', icon: 'folder', parentId: null),
          DocumentFolder(id: 'f2', name: 'SubProject', icon: 'folder', parentId: 'f1'),
          DocumentFolder(id: 'f_empty', name: 'EmptyFolder', icon: 'folder', parentId: null),
        ],
        allList: [
          DocumentSection(
            sectionName: 'Notes',
            items: [
              DocumentItem(
                id: 'i1',
                title: 'Meeting Notes',
                content: 'Line 1\n  Indented Line 2',
                isHidden: false,
                lastModified: '2026-12-01T10:30:00Z',
              ),
            ],
          ),
        ],
      );

      final emptyGroup = DocumentGroup(
        id: 'g_empty',
        groupName: 'Empty Group',
        icon: 'folder',
        sectionCategory: 'Misc',
        allList: [],
      );

      await File('${docsDir.path}/g1.json').writeAsString(jsonEncode(group.toJson()));
      await File('${docsDir.path}/g_empty.json').writeAsString(jsonEncode(emptyGroup.toJson()));

      service = MyServerService();
      await service.stopServer();
      port = await _getUnusedPort();
      await service.saveConfig(MyServerConfig(port: port, password: validPassword));
      final started = await service.startServer();
      expect(started, true);
    });

    tearDown(() async {
      await service.stopServer();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('GET / returns 200 text/html with viewport, fetch to /api/groups, and empty message', () async {
      final res = await _getHtml(port, '/', validPassword);
      expect(res['statusCode'], 200);
      expect(res['contentType'], 'text/html');

      final body = res['body'] as String;
      expect(body, contains('<!DOCTYPE html>'));
      expect(body, contains('<meta name="viewport"'));
      expect(body, contains('/api/groups?password='));
      expect(body, contains('Belum ada grup dokumen'));
    });

    test('GET /browse/:groupId returns HTML with root folders, items, breadcrumb, and YYYY-MM-DD date', () async {
      final res = await _getHtml(port, '/browse/g1', validPassword);
      expect(res['statusCode'], 200);
      expect(res['contentType'], 'text/html');

      final body = res['body'] as String;
      expect(body, contains('<meta name="viewport"'));
      expect(body, contains('Projects'));
      expect(body, contains('Meeting Notes'));
      expect(body, contains('2026-12-01'));
      expect(body, contains('?password=$validPassword'));
    });

    test('GET /browse/:groupId for empty group shows "Grup ini masih kosong"', () async {
      final res = await _getHtml(port, '/browse/g_empty', validPassword);
      expect(res['statusCode'], 200);
      expect(res['body'] as String, contains('Grup ini masih kosong'));
    });

    test('GET /browse/:groupId for non-existent group returns 404', () async {
      final res = await _getHtml(port, '/browse/missing', validPassword);
      expect(res['statusCode'], 404);
    });

    test('GET /browse/:groupId/folder/:fid returns HTML with sub-folders, items, and breadcrumb', () async {
      final res = await _getHtml(port, '/browse/g1/folder/f1', validPassword);
      expect(res['statusCode'], 200);
      expect(res['contentType'], 'text/html');

      final body = res['body'] as String;
      expect(body, contains('SubProject'));
      expect(body, contains('/browse/g1?password=$validPassword'));
    });

    test('GET /browse/:groupId/folder/:fid for empty folder shows "Folder ini masih kosong"', () async {
      // Note: _htmlBrowseFolder lists all visible items in the group if any exist;
      // in g_empty there are no items, or if we check an empty folder in a group without items:
      final emptyFolderGroup = DocumentGroup(
        id: 'g_ef',
        groupName: 'EF Group',
        icon: 'folder',
        sectionCategory: 'Misc',
        folders: [DocumentFolder(id: 'f_ef', name: 'Empty', icon: 'folder', parentId: null)],
        allList: [],
      );
      await File('${docsDir.path}/g_ef.json').writeAsString(jsonEncode(emptyFolderGroup.toJson()));

      final res = await _getHtml(port, '/browse/g_ef/folder/f_ef', validPassword);
      expect(res['statusCode'], 200);
      expect(res['body'] as String, contains('Folder ini masih kosong'));
    });

    test('GET /browse/:groupId/item/:iid returns HTML with content and white-space: pre-wrap', () async {
      final res = await _getHtml(port, '/browse/g1/item/i1', validPassword);
      expect(res['statusCode'], 200);
      expect(res['contentType'], 'text/html');

      final body = res['body'] as String;
      expect(body, contains('Meeting Notes'));
      expect(body, contains('Line 1<br>  Indented Line 2'));
      expect(body, contains('white-space: pre-wrap'));
      expect(body, contains('/browse/g1?password=$validPassword'));
    });
  });
}
