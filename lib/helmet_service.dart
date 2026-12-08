import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// A helmet found from its UDP announcement.
class DiscoveredHelmet {
  final String deviceId;
  final String ipAddress;

  const DiscoveredHelmet({
    required this.deviceId,
    required this.ipAddress,
  });
}

class HelmetService {
  final String ipAddress;

  HelmetService({
    required this.ipAddress,
  });

  /// Listens for ESP32 announcements on UDP port 4211.
  ///
  /// The ESP32 sends: SMART_HELMET|HELMET_001
  /// The ESP32 sends the packet to the phone's hotspot gateway address.
  ///
  /// Keep this listening window shorter than the 10-second discovery timer
  /// in main.dart. The ESP32 announcement interval should be 1 second.
  static Future<List<DiscoveredHelmet>> discoverHelmets({
    Duration timeout = const Duration(seconds: 9),
  }) async {
    print('[HelmetDiscovery] Listening for ESP32 announcements...');

    final RawDatagramSocket socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      4211,
      reuseAddress: true,
    );

    print(
      '[HelmetDiscovery] Listening on '
          '${socket.address.address}:${socket.port}',
    );

    final Map<String, DiscoveredHelmet> found = {};

    final StreamSubscription<RawSocketEvent> subscription =
    socket.listen((RawSocketEvent event) {
      if (event != RawSocketEvent.read) return;

      Datagram? datagram;
      while ((datagram = socket.receive()) != null) {
        try {
          final String message = utf8.decode(datagram!.data).trim();

          print(
            '[HelmetDiscovery] UDP packet from '
                '${datagram.address.address}:${datagram.port}: "$message"',
          );

          final List<String> parts = message.split('|');

          if (parts.length >= 2 && parts[0] == 'SMART_HELMET') {
            final String deviceId = parts[1].trim();

            if (deviceId.isNotEmpty) {
              found[deviceId] = DiscoveredHelmet(
                deviceId: deviceId,
                ipAddress: datagram.address.address,
              );

              print(
                '[HelmetDiscovery] Helmet found: '
                    '$deviceId at ${datagram.address.address}',
              );
            }
          }
        } catch (error) {
          print('[HelmetDiscovery] Error reading UDP packet: $error');
        }
      }
    });

    try {
      await Future<void>.delayed(timeout);

      print(
        '[HelmetDiscovery] Listening finished. '
            'Helmets found: ${found.length}',
      );
    } catch (error) {
      print('[HelmetDiscovery] Discovery listener failed: $error');
      rethrow;
    } finally {
      await subscription.cancel();
      socket.close();
      print('[HelmetDiscovery] UDP listener closed.');
    }

    return found.values.toList(growable: false);
  }

  /// Sends raw 16 kHz, mono, signed 16-bit PCM audio to this helmet.
  /// Wire format: 4-byte big-endian payload length, followed by PCM bytes.
  Future<void> sendVoiceMessage(Uint8List pcmData) async {
    if (pcmData.isEmpty) {
      throw Exception('Recording is empty.');
    }

    const int maxPcmBytes = 16000 * 2 * 15;
    if (pcmData.length > maxPcmBytes) {
      throw Exception('Voice message cannot exceed 15 seconds.');
    }

    Socket? socket;
    try {
      socket = await Socket.connect(
        ipAddress,
        81,
        timeout: const Duration(seconds: 5),
      );

      final header = ByteData(4)..setUint32(0, pcmData.length, Endian.big);
      socket.add(header.buffer.asUint8List());
      socket.add(pcmData);
      await socket.flush();

      final response = await socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));

      if (!response.contains('OK')) {
        throw Exception('Helmet did not confirm audio playback: $response');
      }
    } finally {
      socket?.destroy();
    }
  }

  Future<Map<String, dynamic>> getHelmetData() async {
    final Uri url = Uri.parse('http://$ipAddress/data');

    final http.Response response = await http
        .get(url)
        .timeout(const Duration(seconds: 5));

    if (response.statusCode == 200) {
      final Map<String, dynamic> data =
      jsonDecode(response.body) as Map<String, dynamic>;

      return data;
    } else {
      throw Exception('Failed to load helmet data: ${response.statusCode}');
    }
  }
}
