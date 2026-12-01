import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinitasku/features/myserver/data/services/my_server_service.dart';
import 'package:rutinitasku/features/myserver/presentation/screens/my_server_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<int> _getUnusedPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('07: MyServerScreen — State & UI', () {
    late MyServerService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      service = MyServerService();
      await service.stopServer();
    });

    tearDown(() async {
      await service.stopServer();
    });

    testWidgets('renders idle state with enabled form, Mati badge, Aktifkan Server button, guide, and warning', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MyServerScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Mati'), findsOneWidget);
      expect(find.text('Aktifkan Server'), findsWidgets);
      expect(find.text('Matikan Server'), findsNothing);
      expect(find.byIcon(Icons.copy_rounded), findsNothing);

      final textFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(textFields.length, 2);
      expect(textFields[0].enabled, isNot(false));
      expect(textFields[1].enabled, isNot(false));

      expect(find.textContaining('Panduan'), findsWidgets);
      expect(find.textContaining('Keamanan'), findsWidgets);
    });

    testWidgets('shows SnackBar error when password is empty or port is invalid', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MyServerScreen()));
      await tester.pumpAndSettle();

      // Empty password
      await tester.tap(find.text('Aktifkan Server').first);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(service.isRunning, false);

      // Dismiss SnackBar and enter invalid port
      ScaffoldMessenger.of(tester.element(find.byType(MyServerScreen))).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), '80');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.text('Aktifkan Server').first);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(service.isRunning, false);
    });

    testWidgets('transitions to running state, locks form, shows URL card, copies URL, and stops server', (tester) async {
      final port = (await tester.runAsync(_getUnusedPort))!;
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );

      await tester.pumpWidget(const MaterialApp(home: MyServerScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), '$port');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.text('Aktifkan Server').first);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();

      expect(service.isRunning, true);
      expect(find.text('Berjalan'), findsOneWidget);
      expect(find.text('Matikan Server'), findsOneWidget);
      expect(find.byIcon(Icons.copy_rounded), findsOneWidget);

      final textFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(textFields[0].enabled, false);
      expect(textFields[1].enabled, false);

      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();
      expect(copiedText, contains(':$port/?password=secret'));
      expect(find.byType(SnackBar), findsOneWidget);

      // Stop server
      await tester.ensureVisible(find.text('Matikan Server'));
      await tester.tap(find.text('Matikan Server'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      expect(service.isRunning, false);
      expect(find.text('Mati'), findsOneWidget);
      expect(find.text('Aktifkan Server'), findsWidgets);
    });
  });
}
