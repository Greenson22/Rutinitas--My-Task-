import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rutinitasku/features/myserver/data/services/my_server_service.dart';
import 'package:rutinitasku/features/myserver/models/my_server_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('02: Lifecycle Server — Start, Stop & Validasi', () {
    late MyServerService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = MyServerService();
      await service.stopServer();
    });

    tearDown(() async {
      await service.stopServer();
    });

    test('server is not running on initial load even if myserver_enabled is true', () async {
      SharedPreferences.setMockInitialValues({
        'myserver_enabled': true,
        'myserver_port': 8080,
        'myserver_password': 'secret',
      });
      await service.loadConfig();

      expect(service.config.isEnabled, true);
      expect(service.isRunning, false);
      expect(service.serverUrl, '');
    });

    test('startServer() returns false and sets lastError when password is empty or whitespace', () async {
      await service.saveConfig(const MyServerConfig(port: 0, password: '   '));

      var notified = false;
      void listener() => notified = true;
      service.addListener(listener);

      final result = await service.startServer();

      service.removeListener(listener);
      expect(result, false);
      expect(service.isRunning, false);
      expect(service.lastError, isNotNull);
      expect(service.lastError, isNotEmpty);
      expect(notified, true);
    });

    test('startServer() returns false and sets lastError when port is already in use', () async {
      final occupiedServer = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      final occupiedPort = occupiedServer.port;

      try {
        await service.saveConfig(MyServerConfig(port: occupiedPort, password: 'secret'));
        final result = await service.startServer();

        expect(result, false);
        expect(service.isRunning, false);
        expect(service.lastError, isNotNull);
        expect(service.lastError, isNotEmpty);
      } finally {
        await occupiedServer.close(force: true);
      }
    });

    test('startServer() returns true, sets localIp, isRunning, serverUrl, and notifies listeners', () async {
      await service.saveConfig(const MyServerConfig(port: 0, password: 'secret'));

      var notifyCount = 0;
      void listener() => notifyCount++;
      service.addListener(listener);

      final result = await service.startServer();

      expect(result, true);
      expect(service.isRunning, true);
      expect(service.localIp, isNotEmpty);
      expect(service.serverUrl, 'http://${service.localIp}:0');
      expect(service.lastError, isNull);
      expect(notifyCount, 1);

      // Calling startServer() again without stopServer() returns true without starting a second server
      final secondResult = await service.startServer();
      expect(secondResult, true);
      expect(service.isRunning, true);
      expect(notifyCount, 1);

      // stopServer() closes server and notifies listeners
      await service.stopServer();
      expect(service.isRunning, false);
      expect(service.serverUrl, '');
      expect(notifyCount, 2);

      service.removeListener(listener);
    });

    test('stopServer() refuses subsequent HTTP connections on the same port', () async {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = socket.port;
      await socket.close();

      await service.saveConfig(MyServerConfig(port: port, password: 'secret'));
      expect(await service.startServer(), true);

      await service.stopServer();
      expect(service.isRunning, false);

      final client = HttpClient();
      try {
        await expectLater(
          client.getUrl(Uri.parse('http://127.0.0.1:$port/api/groups')),
          throwsA(isA<SocketException>()),
        );
      } finally {
        client.close(force: true);
      }
    });
  });
}
