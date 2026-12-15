import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smtc_remote/main.dart';

http.Client _fakeClient() {
  return MockClient((request) async {
    final isHealth = request.url.path == '/api/health';
    final payload = isHealth
        ? <String, dynamic>{'name': 'DAOMIY7000P'}
        : <String, dynamic>{
            'available': true,
            'status': 'playing',
            'title': '风夜行',
            'artist': '蒋雪儿 · 风夜行',
            'can_previous': true,
            'can_next': true,
            'can_pause': true,
            'can_play': true,
            'players': [
              {'id': 'kugou', 'name': '酷狗音乐', 'status': 'playing'},
              {'id': 'qq', 'name': 'QQ 音乐', 'status': 'paused'},
              {'id': 'netease', 'name': '网易云音乐', 'status': 'paused'},
            ],
          };
    return http.Response.bytes(
      utf8.encode(jsonEncode(payload)),
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  });
}

Widget _app(http.Client client, ThemeMode mode) {
  SharedPreferences.setMockInitialValues({
    prefsBaseUrl: 'http://computer.local',
    prefsToken: 'test-token',
    prefsPlayer: 'kugou',
  });
  return RepaintBoundary(
    key: const ValueKey('remote-capture'),
    child: MusicRemoteApp(
      initialThemeMode: mode,
      httpClient: client,
      discoverServers: () async => [],
      probeServer: (_) async => false,
    ),
  );
}

void main() {
  testWidgets('remote controls fit sizes and stay above navigation inset', (
    tester,
  ) async {
    final client = _fakeClient();
    tester.view.devicePixelRatio = 1.0;
    addTearDown(client.close);
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewPadding();
      tester.view.resetPadding();
      tester.binding.setSurfaceSize(null);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(640, 360),
      const Size(800, 1280),
    ]) {
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 32);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 32);
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(_app(client, ThemeMode.light));
      await tester.pumpAndSettle();

      expect(find.text('风夜行'), findsOneWidget, reason: '$size');
      expect(find.byTooltip('上一首'), findsOneWidget, reason: '$size');
      expect(find.byTooltip('暂停'), findsOneWidget, reason: '$size');
      expect(find.byTooltip('下一首'), findsOneWidget, reason: '$size');
      final primary = tester.getRect(find.byTooltip('暂停'));
      expect(
        primary.bottom <= size.height - 32,
        isTrue,
        reason: '$size $primary',
      );
      expect(primary.bottom >= size.height - 170, isTrue, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }

    await tester.binding.setSurfaceSize(const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await tester.pumpWidget(_app(client, ThemeMode.dark));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('风夜行'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
