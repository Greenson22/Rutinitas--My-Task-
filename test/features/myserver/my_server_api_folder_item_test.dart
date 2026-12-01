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

  group('05: REST API — Folder & Item', () {
    late MyServerService service;
    late Directory tempDir;
    late Directory docsDir;
    late int port;
    const validPassword = 'secret';

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('myserver_folder_item_test_');
      await StorageService().saveBaseDirSetting(tempDir.path);
      docsDir = await StorageService().getDocumentsDir(tempDir.path);

      final group = DocumentGroup(
        id: 'g1',
        groupName: 'Work Docs',
        icon: 'work',
        sectionCategory: 'Office',
        folders: [
          DocumentFolder(id: 'f1', name: 'Parent Folder', icon: 'folder', parentId: null),
          DocumentFolder(id: 'f2', name: 'Direct Child', icon: 'folder', parentId: 'f1'),
          DocumentFolder(id: 'f3', name: 'Grandchild', icon: 'folder', parentId: 'f2'),
        ],
        allList: [
          DocumentSection(
            sectionName: 'Section 1',
            items: [
              DocumentItem(
                id: 'i1',
                title: 'Visible Doc',
                content: 'Full content here',
                isHidden: false,
                lastModified: '2026-12-01',
              ),
              DocumentItem(
                id: 'i2',
                title: 'Hidden Doc',
                content: 'Secret content',
                isHidden: true,
                lastModified: '2026-12-01',
              ),
            ],
          ),
        ],
      );
      await File('${docsDir.path}/g1.json').writeAsString(jsonEncode(group.toJson()));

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

    test('GET /api/groups/:id/folders/:fid returns 200 with direct subFolders and visible items', () async {
      final res = await _getJson(port, '/api/groups/g1/folders/f1', validPassword);
      expect(res['statusCode'], 200);

      final body = res['body'] as Map<String, dynamic>;
      expect(body['folderId'], 'f1');
      expect(body['folderName'], 'Parent Folder');

      final subFolders = body['subFolders'] as List<dynamic>;
      expect(subFolders.length, 1);
      expect(subFolders.first['id'], 'f2');
      expect(subFolders.first['name'], 'Direct Child');

      final items = body['items'] as List<dynamic>;
      expect(items.length, 1);
      expect(items.first['id'], 'i1');
    });

    test('GET /api/groups/:id/folders/:fid returns 404 when groupId or folderId does not exist', () async {
      final missingGroup = await _getJson(port, '/api/groups/missing/folders/f1', validPassword);
      expect(missingGroup['statusCode'], 404);

      final missingFolder = await _getJson(port, '/api/groups/g1/folders/missing', validPassword);
      expect(missingFolder['statusCode'], 404);
    });

    test('GET /api/groups/:id/items/:iid returns 200 with full item details', () async {
      final res = await _getJson(port, '/api/groups/g1/items/i1', validPassword);
      expect(res['statusCode'], 200);
      expect(res['body'], {
        'id': 'i1',
        'title': 'Visible Doc',
        'content': 'Full content here',
        'lastModified': '2026-12-01',
      });
    });

    test('GET /api/groups/:id/items/:iid returns 404 when groupId or itemId does not exist', () async {
      final missingGroup = await _getJson(port, '/api/groups/missing/items/i1', validPassword);
      expect(missingGroup['statusCode'], 404);

      final missingItem = await _getJson(port, '/api/groups/g1/items/missing', validPassword);
      expect(missingItem['statusCode'], 404);
    });

    test('GET /api/unknown returns 404 JSON', () async {
      final res = await _getJson(port, '/api/unknown', validPassword);
      expect(res['statusCode'], 404);
      expect(res['body'], contains('error'));
    });
  });
}
