import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A computer found on the local network, identified by name rather than IP.
class DiscoveredServer {
  const DiscoveredServer({required this.url, required this.name});

  final String url;
  final String name;
}

class LanDiscovery {
  static const int discoveryPort = 45454;
  static const String _protocolName = 'music-remote';
  static const int _protocolVersion = 1;
  static final InternetAddress _broadcast = InternetAddress('255.255.255.255');

  /// Broadcast a versioned request and return valid, unique devices by name.
  static Future<List<DiscoveredServer>> discover({
    Duration timeout = const Duration(seconds: 2),
    int port = discoveryPort,
    List<InternetAddress>? targets,
  }) async {
    final servers = <String, DiscoveredServer>{};
    RawDatagramSocket? socket;
    StreamSubscription<RawSocketEvent>? subscription;
    Timer? timer;

    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      final finished = Completer<void>();
      void finish() {
        if (!finished.isCompleted) finished.complete();
      }

      subscription = socket.listen(
        (event) {
          if (event != RawSocketEvent.read) return;
          Datagram? datagram;
          while ((datagram = socket!.receive()) != null) {
            final device = _parseAnnouncement(datagram!);
            if (device != null) servers[device.url] = device;
          }
        },
        onError: (_) => finish(),
        onDone: finish,
      );
      timer = Timer(timeout, finish);

      final request = utf8.encode(
        jsonEncode({
          'app': _protocolName,
          'action': 'discover',
          'version': _protocolVersion,
        }),
      );
      for (final target in targets ?? [_broadcast]) {
        try {
          socket.send(request, target, port);
        } on SocketException {
          // One unavailable interface must not hide responses from others.
        }
      }
      await finished.future;
    } finally {
      timer?.cancel();
      await subscription?.cancel();
      socket?.close();
    }
    final result = servers.values.toList()
      ..sort((a, b) => a.url.compareTo(b.url));
    return result;
  }

  static DiscoveredServer? _parseAnnouncement(Datagram datagram) {
    try {
      final decoded = jsonDecode(utf8.decode(datagram.data));
      if (decoded is! Map<String, dynamic> ||
          decoded['app'] != _protocolName ||
          decoded['action'] != 'announce' ||
          decoded['version'] != _protocolVersion) {
        return null;
      }
      final port = decoded['port'];
      if (port is! int || port < 1 || port > 65535) return null;
      final host = datagram.address.address;
      if (datagram.address.type != InternetAddressType.IPv4) return null;
      final name = decoded['name'];
      return DiscoveredServer(
        url: 'http://$host:$port',
        name: name is String ? name : '',
      );
    } on FormatException {
      return null;
    }
  }
}
