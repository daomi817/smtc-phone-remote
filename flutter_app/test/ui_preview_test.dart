import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smtc_remote/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('pairing layout fits small, landscape and tablet screens', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in [
      const Size(320, 568),
      const Size(640, 360),
      const Size(800, 1280),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MusicRemoteApp(
          discoverServers: () async => [],
          probeServer: (_) async => false,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(FilledButton, '连接电脑'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget, reason: '$size');
      expect(
        find.byKey(const ValueKey('theme-toggle')),
        findsOneWidget,
        reason: '$size',
      );
      expect(find.text('酷狗音乐'), findsOneWidget, reason: '$size');
      expect(find.text('QQ 音乐'), findsOneWidget, reason: '$size');
      expect(find.text('网易云音乐'), findsOneWidget, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('pairing layout supports enlarged text', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MusicRemoteApp(
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, '连接电脑'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('remote header fits a narrow screen', (tester) async {
    SharedPreferences.setMockInitialValues({
      prefsBaseUrl: 'http://127.0.0.1:1',
      prefsToken: 'test-token',
      prefsPlayer: 'kugou',
    });
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MusicRemoteApp(
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('音乐遥控'), findsOneWidget);
    expect(find.byTooltip('重新配对'), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-toggle')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
