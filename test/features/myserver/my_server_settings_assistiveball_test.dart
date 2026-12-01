import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinitasku/core/presentation/widgets/settings_dialog.dart';
import 'package:rutinitasku/features/myserver/presentation/screens/my_server_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('08: Settings & AssistiveBall Entry', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('SettingsDialog shows MyServer entry under Jaringan & Akses and navigates to MyServerScreen', (tester) async {
      Route<dynamic>? pushedRoute;
      final observer = _RecordingObserver(onPushed: (route) => pushedRoute = route);

      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [observer],
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => SettingsDialog(
                      currentBaseDir: '/tmp',
                      onEncryptionToggled: () {},
                      onSave: (_) {},
                    ),
                  );
                },
                child: const Text('Open Settings'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('MyServer'), 200);
      expect(find.text('MyServer'), findsOneWidget);
      expect(find.byIcon(Icons.dns_rounded), findsOneWidget);

      await tester.tap(find.text('MyServer'));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsDialog), findsNothing);
      expect(find.byType(MyServerScreen), findsOneWidget);
      expect(pushedRoute?.settings.name, 'MyServer');
    });
  });
}

class _RecordingObserver extends NavigatorObserver {
  final void Function(Route<dynamic> route) onPushed;
  _RecordingObserver({required this.onPushed});

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onPushed(route);
    super.didPush(route, previousRoute);
  }
}
