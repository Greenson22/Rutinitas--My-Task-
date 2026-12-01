import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rutinitasku/features/myserver/data/services/my_server_service.dart';
import 'package:rutinitasku/features/myserver/models/my_server_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<int> _getUnusedPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

Future<HttpClientResponse> _sendRequest({
  required int port,
  required String method,
  required String path,
  Map<String, String>? headers,
}) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('http://127.0.0.1:$port$path');
    final request = await client.openUrl(method, uri);
    headers?.forEach((key, value) {
      request.headers.set(key, value);
    });
    return await request.close();
  } finally {
    client.close(force: false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('03: Auth Middleware & CORS', () {
    late MyServerService service;
    late int port;
    const validPassword = 'BENAR';

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = MyServerService();
      await service.stopServer();
      port = await _getUnusedPort();
      await service.saveConfig(MyServerConfig(port: port, password: validPassword));
      final started = await service.startServer();
      expect(started, true);
    });

    tearDown(() async {
      await service.stopServer();
    });

    test('request without password or Authorization returns 401 JSON with CORS headers', () async {
      final response = await _sendRequest(port: port, method: 'GET', path: '/api/groups');
      final body = await response.transform(utf8.decoder).join();

      expect(response.statusCode, 401);
      expect(response.headers.contentType?.mimeType, 'application/json');
      expect(jsonDecode(body), contains('error'));
      expect(response.headers.value('access-control-allow-origin'), '*');
      expect(response.headers.value('access-control-allow-methods'), 'GET, OPTIONS');
    });

    test('request with wrong ?password returns 401', () async {
      final response = await _sendRequest(port: port, method: 'GET', path: '/api/groups?password=salah');
      await response.drain<void>();

      expect(response.statusCode, 401);
      expect(response.headers.value('access-control-allow-origin'), '*');
      expect(response.headers.value('access-control-allow-methods'), 'GET, OPTIONS');
    });

    test('request with wrong Authorization Bearer returns 401', () async {
      final response = await _sendRequest(
        port: port,
        method: 'GET',
        path: '/api/groups',
        headers: {'Authorization': 'Bearer salah'},
      );
      await response.drain<void>();

      expect(response.statusCode, 401);
      expect(response.headers.value('access-control-allow-origin'), '*');
      expect(response.headers.value('access-control-allow-methods'), 'GET, OPTIONS');
    });

    test('request with valid ?password is forwarded to handler (not 401) and includes CORS headers', () async {
      final response = await _sendRequest(port: port, method: 'GET', path: '/nonexistent?password=$validPassword');
      await response.drain<void>();

      expect(response.statusCode, 404);
      expect(response.headers.value('access-control-allow-origin'), '*');
      expect(response.headers.value('access-control-allow-methods'), 'GET, OPTIONS');
    });

    test('request with valid Authorization Bearer is forwarded to handler (not 401)', () async {
      final response = await _sendRequest(
        port: port,
        method: 'GET',
        path: '/nonexistent',
        headers: {'Authorization': 'Bearer $validPassword'},
      );
      await response.drain<void>();

      expect(response.statusCode, 404);
      expect(response.headers.value('access-control-allow-origin'), '*');
      expect(response.headers.value('access-control-allow-methods'), 'GET, OPTIONS');
    });

    test('OPTIONS request is forwarded without password check and includes CORS headers', () async {
      final response = await _sendRequest(port: port, method: 'OPTIONS', path: '/api/groups');
      await response.drain<void>();

      expect(response.statusCode, isNot(401));
      expect(response.headers.value('access-control-allow-origin'), '*');
      expect(response.headers.value('access-control-allow-methods'), 'GET, OPTIONS');
    });

    test('query param ?password takes priority over Authorization header', () async {
      // Valid query param + wrong header => allowed (not 401)
      final allowRes = await _sendRequest(
        port: port,
        method: 'GET',
        path: '/nonexistent?password=$validPassword',
        headers: {'Authorization': 'Bearer salah'},
      );
      await allowRes.drain<void>();
      expect(allowRes.statusCode, 404);

      // Wrong query param + valid header => rejected (401)
      final denyRes = await _sendRequest(
        port: port,
        method: 'GET',
        path: '/nonexistent?password=salah',
        headers: {'Authorization': 'Bearer $validPassword'},
      );
      await denyRes.drain<void>();
      expect(denyRes.statusCode, 401);
    });
  });
}
