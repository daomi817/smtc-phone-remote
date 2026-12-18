import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smtc_remote/lan_discovery.dart';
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

  testWidgets('returning user sees a loading state before first status', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final client = MockClient((request) => pending.future);
    addTearDown(client.close);
    SharedPreferences.setMockInitialValues({
      prefsBaseUrl: 'http://computer.local',
      prefsToken: 'test-token',
      prefsPlayer: 'kugou',
    });

    await tester.pumpWidget(
      MusicRemoteApp(
        httpClient: client,
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('正在获取播放状态…'), findsOneWidget);
    expect(find.text('暂时没有可用播放器'), findsNothing);

    pending.complete(http.Response('{}', 500));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('network failure shows connection recovery, not missing player', (
    tester,
  ) async {
    final client = MockClient(
      (request) async => throw http.ClientException('offline'),
    );
    addTearDown(client.close);
    SharedPreferences.setMockInitialValues({
      prefsBaseUrl: 'http://computer.local',
      prefsToken: 'test-token',
    });

    await tester.pumpWidget(
      MusicRemoteApp(
        httpClient: client,
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('暂时无法连接电脑'), findsOneWidget);
    expect(find.text('暂时没有可用播放器'), findsNothing);
    expect(find.text('重试连接'), findsOneWidget);
    expect(find.text('重新查找电脑'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('reconnect asks for confirmation before clearing pairing', (
    tester,
  ) async {
    final client = _fakeClient();
    addTearDown(client.close);
    SharedPreferences.setMockInitialValues({
      prefsBaseUrl: 'http://computer.local',
      prefsToken: 'test-token',
      prefsPlayer: 'kugou',
    });

    await tester.pumpWidget(
      MusicRemoteApp(
        httpClient: client,
        discoverServers: () async => [],
        probeServer: (_) async => false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('重新配对'));
    await tester.pumpAndSettle();
    expect(find.text('重新配对？'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    expect(find.text('重新配对？'), findsNothing);
    expect(find.text('音乐遥控'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(prefsToken), 'test-token');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('discovery keeps the saved computer when multiple PCs respond', (
    tester,
  ) async {
    final requestedHosts = <String>[];
    final client = MockClient((request) async {
      requestedHosts.add(request.url.host);
      final isHealth = request.url.path == '/api/health';
      final payload = isHealth
          ? <String, dynamic>{'name': '我的电脑'}
          : <String, dynamic>{
              'available': true,
              'status': 'playing',
              'title': '风夜行',
              'artist': '蒋雪儿',
              'can_previous': true,
              'can_next': true,
              'can_pause': true,
              'can_play': true,
              'players': [
                {'id': 'kugou', 'name': '酷狗音乐', 'status': 'playing'},
              ],
            };
      return http.Response.bytes(
        utf8.encode(jsonEncode(payload)),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    SharedPreferences.setMockInitialValues({
      prefsBaseUrl: 'http://192.168.1.50:8765',
      prefsToken: 'test-token',
      prefsPlayer: 'kugou',
    });

    await tester.pumpWidget(
      MusicRemoteApp(
        httpClient: client,
        discoverServers: () async => const [
          DiscoveredServer(url: 'http://192.168.1.60:8765', name: '别的电脑'),
          DiscoveredServer(url: 'http://192.168.1.50:8765', name: '我的电脑'),
        ],
        probeServer: (_) async => true,
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedHosts, isNotEmpty);
    expect(requestedHosts.every((host) => host == '192.168.1.50'), isTrue);
    expect(find.text('风夜行'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(prefsToken), 'test-token');
    expect(prefs.getString(prefsBaseUrl), 'http://192.168.1.50:8765');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('paired session is not switched to another discovered PC', (
    tester,
  ) async {
    final requestedHosts = <String>[];
    final probedUrls = <String>[];
    final client = MockClient((request) async {
      requestedHosts.add(request.url.host);
      final isHealth = request.url.path == '/api/health';
      final payload = isHealth
          ? <String, dynamic>{'name': '我的电脑'}
          : <String, dynamic>{
              'available': true,
              'status': 'paused',
              'title': '风夜行',
              'artist': '蒋雪儿',
              'can_previous': true,
              'can_next': true,
              'can_pause': true,
              'can_play': true,
              'players': [
                {'id': 'kugou', 'name': '酷狗音乐', 'status': 'paused'},
              ],
            };
      return http.Response.bytes(
        utf8.encode(jsonEncode(payload)),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    SharedPreferences.setMockInitialValues({
      prefsBaseUrl: 'http://192.168.1.50:8765',
      prefsToken: 'test-token',
      prefsPlayer: 'kugou',
    });

    await tester.pumpWidget(
      MusicRemoteApp(
        httpClient: client,
        discoverServers: () async => const [
          DiscoveredServer(url: 'http://192.168.1.60:8765', name: '别的电脑'),
        ],
        probeServer: (url) async {
          probedUrls.add(url);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(probedUrls, isEmpty);
    expect(requestedHosts.every((host) => host == '192.168.1.50'), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(prefsToken), 'test-token');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
