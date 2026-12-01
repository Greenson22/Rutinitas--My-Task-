import 'package:flutter_test/flutter_test.dart';
import 'package:rutinitasku/features/myserver/data/services/my_server_service.dart';
import 'package:rutinitasku/features/myserver/models/my_server_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('01: Config & Penyimpanan', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('MyServerConfig has default values: isEnabled=false, port=8080, password=""', () {
      const config = MyServerConfig();
      expect(config.isEnabled, false);
      expect(config.port, 8080);
      expect(config.password, '');
    });

    test('copyWith produces a new instance with updated fields and preserves others', () {
      const original = MyServerConfig(
        isEnabled: false,
        port: 8080,
        password: 'secret',
      );

      final updatedPort = original.copyWith(port: 9090);
      expect(updatedPort.isEnabled, false);
      expect(updatedPort.port, 9090);
      expect(updatedPort.password, 'secret');

      final updatedAll = original.copyWith(
        isEnabled: true,
        port: 3000,
        password: 'newpassword',
      );
      expect(updatedAll.isEnabled, true);
      expect(updatedAll.port, 3000);
      expect(updatedAll.password, 'newpassword');
    });

    test('loadConfig() uses default values when SharedPreferences is empty', () async {
      final service = MyServerService();
      await service.loadConfig();

      expect(service.config.isEnabled, false);
      expect(service.config.port, 8080);
      expect(service.config.password, '');
    });

    test('saveConfig(config) saves to SharedPreferences with exact keys and notifies listeners', () async {
      final service = MyServerService();
      var notified = false;
      void listener() => notified = true;
      service.addListener(listener);

      const newConfig = MyServerConfig(
        isEnabled: true,
        port: 9000,
        password: 'mypassword',
      );

      await service.saveConfig(newConfig);

      expect(notified, true);
      service.removeListener(listener);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('myserver_port'), 9000);
      expect(prefs.getString('myserver_password'), 'mypassword');
      expect(prefs.getBool('myserver_enabled'), true);
    });

    test('loadConfig() returns exact same values after saveConfig() and does not auto-start server', () async {
      final service = MyServerService();
      const savedConfig = MyServerConfig(
        isEnabled: true,
        port: 8888,
        password: 'testpass',
      );

      await service.saveConfig(savedConfig);
      await service.loadConfig();

      expect(service.config.isEnabled, true);
      expect(service.config.port, 8888);
      expect(service.config.password, 'testpass');
      expect(service.isRunning, false);
    });
  });
}
