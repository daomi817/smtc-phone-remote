import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smtc_remote/lan_discovery.dart';

void main() {
  late RawDatagramSocket server;
  late StreamSubscription<RawSocketEvent> subscription;

  setUp(() async {
    server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  });

  tearDown(() async {
    await subscription.cancel();
    server.close();
  });

  test(
    'discovers valid server and ignores invalid or duplicate replies',
    () async {
      subscription = server.listen((event) {
        if (event != RawSocketEvent.read) return;
        final request = server.receive();
        if (request == null) return;
        final query = jsonDecode(utf8.decode(request.data));
        expect(query, {
          'app': 'music-remote',
          'action': 'discover',
          'version': 1,
        });

        server.send(utf8.encode('not-json'), request.address, request.port);
        for (var index = 0; index < 2; index += 1) {
          server.send(
            utf8.encode(
              jsonEncode({
                'app': 'music-remote',
                'action': 'announce',
                'version': 1,
                'port': 8765,
                'name': '测试电脑',
              }),
            ),
            request.address,
            request.port,
          );
        }
      });

      final servers = await LanDiscovery.discover(
        timeout: const Duration(milliseconds: 150),
        port: server.port,
        targets: [InternetAddress.loopbackIPv4],
      );

      expect(servers.map((device) => device.url), ['http://127.0.0.1:8765']);
      expect(servers.single.name, '测试电脑');
    },
  );

  test('returns an empty list when no server responds', () async {
    subscription = server.listen((event) {
      if (event != RawSocketEvent.read) return;
      while (server.receive() != null) {
        // Drain the request but deliberately do not reply.
      }
    });
    final servers = await LanDiscovery.discover(
      timeout: const Duration(milliseconds: 50),
      port: server.port,
      targets: [InternetAddress.loopbackIPv4],
    );
    expect(servers, isEmpty);
  });
}
