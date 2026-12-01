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

Future<Map<String, dynamic>> _getJson(int port, String path, String password) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('http://127.0.0.1:$port$path?password=$password');
    final request = await client.getUrl(uri);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return {
      'statusCode': response.statusCode,
      'body': jsonDecode(body) as Map<String, dynamic>,
    };
  } finally {
    client.close(force: false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('04: REST API — Grup & Filter isHidden', () {
    late MyServerService service;
    late Directory tempDir;
    late Directory docsDir;
    late int port;
    const validPassword = 'secret';

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('myserver_groups_test_');
      await StorageService().saveBaseDirSetting(tempDir.path);
      docsDir = await StorageService().getDocumentsDir(tempDir.path);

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

    test('GET /api/groups returns 200 with empty list when no groups exist', () async {
      final res = await _getJson(port, '/api/groups', validPassword);
      expect(res['statusCode'], 200);
      expect(res['body'], {'groups': []});
    });

    test('GET /api/groups returns visible groups, skips hidden groups and invalid JSON', () async {
      final visibleGroup = DocumentGroup(
        id: 'g1',
        groupName: 'Work Docs',
        icon: 'work',
        sectionCategory: 'Office',
        isHidden: false,
        allList: [],
      );
      final hiddenGroup = DocumentGroup(
        id: 'g2',
        groupName: 'Secret Docs',
        icon: 'lock',
        sectionCategory: 'Private',
        isHidden: true,
        allList: [],
      );

      await File('${docsDir.path}/g1.json').writeAsString(jsonEncode(visibleGroup.toJson()));
      await File('${docsDir.path}/g2.json').writeAsString(jsonEncode(hiddenGroup.toJson()));
      await File('${docsDir.path}/corrupt.json').writeAsString('not-valid-json{{{');

      final res = await _getJson(port, '/api/groups', validPassword);
      expect(res['statusCode'], 200);
      final groups = res['body']['groups'] as List<dynamic>;
      expect(groups.length, 1);
      expect(groups.first, {
        'id': 'g1',
        'name': 'Work Docs',
        'icon': 'work',
        'section': 'Office',
      });
    });

    test('GET /api/groups/:id returns group detail with root folders and visible items', () async {
      final group = DocumentGroup(
        id: 'g1',
        groupName: 'Work Docs',
        icon: 'work',
        sectionCategory: 'Office',
        folders: [
          DocumentFolder(id: 'f_root', name: 'Root Folder', icon: 'folder', parentId: null),
          DocumentFolder(id: 'f_sub', name: 'Sub Folder', icon: 'folder', parentId: 'f_root'),
        ],
        allList: [
          DocumentSection(
            sectionName: 'Section 1',
            items: [
              DocumentItem(id: 'i1', title: 'Visible Item', content: 'Hello', isHidden: false, lastModified: '2026-12-01'),
              DocumentItem(id: 'i2', title: 'Hidden Item', content: 'Secret', isHidden: true, lastModified: '2026-12-01'),
            ],
          ),
        ],
      );

      await File('${docsDir.path}/g1.json').writeAsString(jsonEncode(group.toJson()));

      final res = await _getJson(port, '/api/groups/g1', validPassword);
      expect(res['statusCode'], 200);

      final body = res['body'] as Map<String, dynamic>;
      expect(body['id'], 'g1');
      expect(body['name'], 'Work Docs');
      expect(body['icon'], 'work');
      expect(body['section'], 'Office');

      final folders = body['folders'] as List<dynamic>;
      expect(folders.length, 1);
      expect(folders.first['id'], 'f_root');

      final items = body['items'] as List<dynamic>;
      expect(items.length, 1);
      expect(items.first['id'], 'i1');
      expect(items.first['title'], 'Visible Item');
      expect(items.first['lastModified'], '2026-12-01');
    });

    test('GET /api/groups/:id returns 404 JSON when group does not exist', () async {
      final res = await _getJson(port, '/api/groups/missing', validPassword);
      expect(res['statusCode'], 404);
      expect(res['body'], contains('error'));
    });
  });
}
