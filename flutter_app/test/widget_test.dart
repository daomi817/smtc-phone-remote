import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smtc_remote/lan_discovery.dart';
import 'package:smtc_remote/main.dart';

void main() {
  testWidgets('shows pairing screen on first launch', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MusicRemoteApp(
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('音乐遥控器'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '连接电脑'), findsOneWidget);
    // Only the pairing code is editable; the computer address is never shown.
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('未找到电脑'), findsOneWidget);
  });

  testWidgets('auto discovery shows the computer name, not its address', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MusicRemoteApp(
        discoverServers: () async => [
          const DiscoveredServer(url: 'http://192.168.1.50:8765', name: '我的电脑'),
        ],
        probeServer: (_) async => true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的电脑'), findsOneWidget);
    expect(find.text('已发现电脑：我的电脑'), findsOneWidget);
    expect(find.text('http://192.168.1.50:8765'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('theme icon directly toggles and persists light and dark', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MusicRemoteApp(
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();

    ThemeMode currentMode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode ??
        ThemeMode.light;
    final context = tester.element(find.text('音乐遥控器'));
    final prefs = await SharedPreferences.getInstance();
    final toggle = find.byKey(const ValueKey('theme-toggle'));

    expect(currentMode(), ThemeMode.light);
    expect(find.text('跟随系统'), findsNothing);
    expect(find.byType(PopupMenuButton<ThemeMode>), findsNothing);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(currentMode(), ThemeMode.dark);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(prefs.getString(prefsThemeMode), ThemeMode.dark.name);
    var overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(overlay.value.statusBarIconBrightness, Brightness.light);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(currentMode(), ThemeMode.light);
    expect(Theme.of(context).brightness, Brightness.light);
    expect(prefs.getString(prefsThemeMode), ThemeMode.light.name);
    overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(overlay.value.statusBarColor, const Color(0x00000000));
    expect(overlay.value.statusBarIconBrightness, Brightness.dark);
  });

  testWidgets('legacy system preference migrates to light', (tester) async {
    SharedPreferences.setMockInitialValues({prefsThemeMode: 'system'});
    await tester.pumpWidget(
      MusicRemoteApp(
        initialThemeMode: ThemeMode.system,
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });

  testWidgets('content avoids status bar without reserving bottom blank band', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MusicRemoteApp(
        initialThemeMode: ThemeMode.light,
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();

    final safeArea = tester.widget<SafeArea>(
      find
          .ancestor(of: find.text('音乐遥控器'), matching: find.byType(SafeArea))
          .first,
    );
    expect(safeArea.top, isTrue);
    expect(safeArea.bottom, isFalse);
    expect(safeArea.left, isTrue);
    expect(safeArea.right, isTrue);
  });
}
