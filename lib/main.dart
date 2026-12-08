
import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:record/record.dart';

import 'package:flutter/material.dart';
import 'helmet_service.dart';

void main() {
  runApp(const SmartHelmetApp());
}

class SmartHelmetApp extends StatelessWidget {
  const SmartHelmetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Helmet',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF163D70),
        ),
        fontFamily: 'Roboto',
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  HelmetService? helmetService;

  Map<String, dynamic>? helmetData;
  final List<Map<String, double>> sensorHistory = [];

  Timer? refreshTimer;
  Timer? discoveryTimer;
  DateTime? lastHistorySampleAt;

  bool isLoading = true;
  bool isFetching = false;
  bool isDiscovering = false;
  String? errorMessage;
  String? discoveredHelmetId;
  String? discoveredIpAddress;

  @override
  void initState() {
    super.initState();

    discoverHelmet();

    // Refresh the rolling ECG window 5 times per second.
    // The ESP32 still samples ECG at 250 Hz; this only controls
    // how often Flutter receives and redraws the latest buffer.
    refreshTimer = Timer.periodic(
      const Duration(milliseconds: 200),
          (Timer timer) {
        getHelmetData();
      },
    );

    // Search again periodically in case the ESP32 receives a new IP.
    discoveryTimer = Timer.periodic(
      const Duration(seconds: 10),
          (Timer timer) {
        discoverHelmet();
      },
    );
  }

  Future<void> discoverHelmet() async {
    if (isDiscovering) return;

    isDiscovering = true;

    try {
      final List<DiscoveredHelmet> helmets =
      await HelmetService.discoverHelmets();

      if (!mounted) return;

      if (helmets.isEmpty) {
        if (helmetService == null) {
          setState(() {
            isLoading = false;
            errorMessage = 'No helmet discovered on this Wi-Fi network.';
          });
        }
        return;
      }

      // This dashboard currently displays one helmet card.
      // It selects the first discovered helmet automatically.
      final DiscoveredHelmet helmet = helmets.first;

      final bool addressChanged =
          discoveredIpAddress != helmet.ipAddress ||
              discoveredHelmetId != helmet.deviceId;

      if (addressChanged) {
        setState(() {
          discoveredIpAddress = helmet.ipAddress;
          discoveredHelmetId = helmet.deviceId;
          helmetService = HelmetService(ipAddress: helmet.ipAddress);
          helmetData = null;
          isLoading = true;
          errorMessage = null;
        });

        await getHelmetData();
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = 'Discovery error: $error';
        isLoading = false;
      });
    } finally {
      isDiscovering = false;
    }
  }

  Future<void> getHelmetData() async {
    if (isFetching || helmetService == null) return;

    isFetching = true;

    try {
      final Map<String, dynamic> data =
      await helmetService!.getHelmetData();

      if (!mounted) return;

      setState(() {
        helmetData = data;
        // Keep the slower environmental history at one point every 3 seconds.
        // ECG itself is refreshed more frequently above.
        final DateTime now = DateTime.now();
        if (lastHistorySampleAt == null ||
            now.difference(lastHistorySampleAt!) >= const Duration(seconds: 3)) {
          sensorHistory.add({
            'temperature': (data['temperature'] as num?)?.toDouble() ?? 0,
            'humidity': (data['humidity'] as num?)?.toDouble() ?? 0,
            'gas_raw': (data['gas_raw'] as num?)?.toDouble() ?? 0,
            'vibration': (data['vibration'] as num?)?.toDouble() ?? 0,
          });
          if (sensorHistory.length > 60) sensorHistory.removeAt(0);
          lastHistorySampleAt = now;
        }
        errorMessage = null;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        helmetData = null;
        errorMessage = error.toString();
        isLoading = false;
      });
    } finally {
      isFetching = false;
    }
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    discoveryTimer?.cancel();
    super.dispose();
  }

  bool get isOnline {
    return helmetData != null &&
        helmetData!['status'] == 'online';
  }

  bool get hasAlarm {
    return helmetData?['alarm'] == true;
  }

  @override
  Widget build(BuildContext context) {
    final String helmetId =
        helmetData?['device_id']?.toString() ?? '';

    final int connectedCount = isOnline ? 1 : 0;

    final int offlineCount = isLoading
        ? 0
        : (isOnline ? 0 : 1);

    final int activeAlerts =
    isOnline && hasAlarm ? 1 : 0;

    final int workersSafe =
    isOnline && !hasAlarm ? 1 : 0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF163D70),
        foregroundColor: Colors.white,
        title: const Text(
          'Smart Helmet',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              'Monitor your workers safety',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: StatCard(
                    title: 'Connected Helmets',
                    value: isLoading
                        ? '--'
                        : connectedCount.toString().padLeft(2, '0'),
                    icon: Icons.sensors,
                    color: const Color(0xFF2476D2),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: StatCard(
                    title: 'Active Alerts',
                    value: isLoading
                        ? '--'
                        : activeAlerts.toString().padLeft(2, '0'),
                    icon: Icons.warning_amber_rounded,
                    color: const Color(0xFFE64B4B),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: StatCard(
                    title: 'Workers Safe',
                    value: isLoading
                        ? '--'
                        : workersSafe.toString().padLeft(2, '0'),
                    icon: Icons.health_and_safety,
                    color: const Color(0xFF20A477),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: StatCard(
                    title: 'Offline Helmets',
                    value: isLoading
                        ? '--'
                        : offlineCount.toString().padLeft(2, '0'),
                    icon: Icons.wifi_off,
                    color: const Color(0xFF777F8C),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            const Text(
              'Helmets Overview',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 14),

            if (isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (isOnline)
              HelmetCard(
                helmetId: helmetId,
                data: helmetData!,
                isOnline: true,
                service: helmetService!,
                sensorHistory: sensorHistory,
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.sensors_off,
                      size: 45,
                      color: Colors.grey.shade500,
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'No Helmets Connected',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      'Waiting for helmet connection...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 25),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    isOnline ? Icons.wifi : Icons.wifi_off,
                    color: isOnline
                        ? const Color(0xFF20A477)
                        : Colors.grey,
                    size: 28,
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'System Status',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          isOnline
                              ? 'Helmet connected successfully'
                              : 'Waiting for helmet connection',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Text(
                    isLoading
                        ? 'LOADING'
                        : (isOnline ? 'ONLINE' : 'OFFLINE'),
                    style: TextStyle(
                      color: isOnline
                          ? const Color(0xFF20A477)
                          : Colors.grey,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            if (errorMessage != null && !isLoading)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Connection error: $errorMessage',
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                  ),
                ),
              ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class HelmetCard extends StatelessWidget {
  final String helmetId;
  final Map<String, dynamic> data;
  final bool isOnline;
  final HelmetService service;
  final List<Map<String, double>> sensorHistory;

  const HelmetCard({
    super.key,
    required this.helmetId,
    required this.data,
    required this.isOnline,
    required this.service,
    required this.sensorHistory,
  });

  String formatValue(String key, {int decimals = 2}) {
    final dynamic value = data[key];

    if (value is num) {
      return value.toStringAsFixed(decimals);
    }

    return '--';
  }

  @override
  Widget build(BuildContext context) {
    final bool alarm = data['alarm'] == true;
    final bool mpuReady = data['mpu_ready'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),

      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ),

        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 8,
          ),

          childrenPadding: const EdgeInsets.fromLTRB(
            18,
            0,
            18,
            18,
          ),

          leading: const Icon(
            Icons.health_and_safety,
            size: 38,
            color: Color(0xFF2476D2),
          ),

          title: Text(
            helmetId,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),

          subtitle: Row(
            children: [
              const Text(
                'Smart Helmet Device',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),

              const Spacer(),

              Text(
                isOnline ? 'ONLINE' : 'OFFLINE',
                style: TextStyle(
                  color: isOnline
                      ? const Color(0xFF20A477)
                      : Colors.red,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          children: [
            VoiceMessagePanel(service: service, isOnline: isOnline),

            const Divider(),

            const SizedBox(height: 12),

            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Sensor Readings',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: SensorTile(
                    title: 'Temperature',
                    value: '${formatValue('temperature')} °C',
                    icon: Icons.thermostat,
                    color: const Color(0xFFE67E22),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: SensorTile(
                    title: 'Humidity',
                    value: '${formatValue('humidity')} %',
                    icon: Icons.water_drop,
                    color: const Color(0xFF2476D2),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: SensorTile(
                    title: 'Gas Raw',
                    value: formatValue('gas_raw', decimals: 0),
                    icon: Icons.air,
                    color: const Color(0xFF20A477),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: SensorTile(
                    title: 'Vibration',
                    value: formatValue('vibration'),
                    icon: Icons.vibration,
                    color: const Color(0xFF8E44AD),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: SensorTile(
                    title: 'Gyro Magnitude',
                    value: formatValue('gyro_magnitude'),
                    icon: Icons.screen_rotation,
                    color: const Color(0xFF607D8B),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: SensorTile(
                    title: 'MPU6050',
                    value: mpuReady ? 'READY' : 'ERROR',
                    icon: Icons.memory,
                    color: mpuReady
                        ? const Color(0xFF20A477)
                        : Colors.red,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            HeartMonitorPanel(data: data),

            const SizedBox(height: 14),

            SensorHistoryChart(history: sensorHistory),

            const SizedBox(height: 18),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: alarm
                    ? const Color(0xFFFFEEEE)
                    : const Color(0xFFEAF8F1),
                borderRadius: BorderRadius.circular(12),
              ),

              child: Row(
                children: [
                  Icon(
                    alarm
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline,
                    color: alarm
                        ? Colors.red
                        : const Color(0xFF20A477),
                    size: 25,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      alarm
                          ? 'ALARM ACTIVE'
                          : 'NO ACTIVE ALARM',
                      style: TextStyle(
                        color: alarm
                            ? Colors.red
                            : const Color(0xFF20A477),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VoiceMessagePanel extends StatefulWidget {
  final HelmetService service;
  final bool isOnline;

  const VoiceMessagePanel({
    super.key,
    required this.service,
    required this.isOnline,
  });

  @override
  State<VoiceMessagePanel> createState() => _VoiceMessagePanelState();
}

class _VoiceMessagePanelState extends State<VoiceMessagePanel> {
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _audioSubscription;
  final List<int> _audioBytes = [];
  Timer? _recordingTimer;
  int _seconds = 0;
  bool _isRecording = false;
  bool _isSending = false;
  bool _hasRecording = false;

  Future<void> _startRecording() async {
    if (!widget.isOnline || _isRecording || _isSending) return;

    try {
      final bool allowed = await _recorder.hasPermission();
      if (!allowed) {
        _showMessage('Please allow microphone permission.');
        return;
      }

      _audioBytes.clear();
      _seconds = 0;

      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: false,
          echoCancel: true,
          noiseSuppress: true,
        ),
      );

      _audioSubscription = stream.listen(
            (chunk) => _audioBytes.addAll(chunk),
        onError: (Object error) {
          _showMessage('Recording error: $error');
        },
      );

      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _hasRecording = false;
      });

      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        setState(() => _seconds++);
        if (_seconds >= 15) {
          _stopRecording();
        }
      });
    } catch (error) {
      _showMessage('Could not start recording: $error');
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    _recordingTimer?.cancel();
    _recordingTimer = null;

    try {
      await _recorder.stop();
      await _audioSubscription?.cancel();
      _audioSubscription = null;

      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _hasRecording = _audioBytes.isNotEmpty;
      });

      if (_audioBytes.isEmpty) {
        _showMessage('No audio was recorded. Try again.');
      }
    } catch (error) {
      if (mounted) setState(() => _isRecording = false);
      _showMessage('Could not stop recording: $error');
    }
  }

  Future<void> _sendRecording() async {
    if (!_hasRecording || _isSending || !widget.isOnline) return;

    setState(() => _isSending = true);
    try {
      final pcm = Uint8List.fromList(_audioBytes);
      await widget.service.sendVoiceMessage(pcm);
      if (!mounted) return;
      setState(() {
        _hasRecording = false;
        _audioBytes.clear();
      });
      _showMessage('Voice message sent to ${widget.service.ipAddress}.');
    } catch (error) {
      _showMessage('Failed to send voice message: $error');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioSubscription?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String time = '00:${_seconds.toString().padLeft(2, '0')} / 00:15';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14, bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF5FC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.mic, color: Color(0xFF163D70)),
              SizedBox(width: 8),
              Text(
                'Voice message to helmet',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _isRecording ? 'Recording... $time' : (_hasRecording ? 'Recording ready to send' : 'Maximum recording time: 15 seconds'),
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (!widget.isOnline || _isSending)
                      ? null
                      : (_isRecording ? _stopRecording : _startRecording),
                  icon: Icon(_isRecording ? Icons.stop : Icons.mic),
                  label: Text(_isRecording ? 'Stop' : 'Record voice'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _isRecording ? Colors.red : const Color(0xFF163D70),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_hasRecording && !_isRecording && !_isSending && widget.isOnline)
                      ? _sendRecording
                      : null,
                  icon: _isSending
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.send),
                  label: Text(_isSending ? 'Sending...' : 'Send'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF163D70),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SensorTile extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const SensorTile({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6FA),
        borderRadius: BorderRadius.circular(12),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: color,
            size: 23,
          ),

          const SizedBox(height: 10),

          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: color,
            size: 28,
          ),

          const SizedBox(height: 12),

          Text(
            value,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}


class HeartMonitorPanel extends StatelessWidget {
  final Map<String, dynamic> data;
  const HeartMonitorPanel({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final bpm = data['heart_rate'];
    final samplesRaw = data['ecg_samples'];
    final samples = samplesRaw is List
        ? samplesRaw.whereType<num>().map((e) => e.toDouble()).toList()
        : <double>[];
    final bpmText = bpm is num && bpm > 0 ? bpm.toStringAsFixed(0) : '--';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.favorite, color: Colors.red),
            SizedBox(width: 8),
            Text('Heart Monitor', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(bpmText, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
            const Padding(
              padding: EdgeInsets.only(bottom: 7, left: 7),
              child: Text('BPM', style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
            ),
            const Spacer(),
            Text(samples.isEmpty ? 'Waiting for ECG' : 'ECG signal received',
                style: TextStyle(fontSize: 11, color: samples.isEmpty ? Colors.grey : Colors.green)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 120,
            width: double.infinity,
            child: samples.length < 2
                ? const Center(child: Text('Waiting for ECG samples from ESP32...', style: TextStyle(color: Colors.black45, fontSize: 12)))
                : CustomPaint(painter: SignalChartPainter(samples)),
          ),
          const SizedBox(height: 5),
          const Text('ECG raw signal • Not a medical diagnosis',
              style: TextStyle(fontSize: 10, color: Colors.black45)),
        ],
      ),
    );
  }
}

class SensorHistoryChart extends StatelessWidget {
  final List<Map<String, double>> history;
  const SensorHistoryChart({super.key, required this.history});

  @override
  Widget build(BuildContext context) {
    final series = <String, List<double>>{
      'Temperature (°C)': history.map((e) => e['temperature'] ?? 0).toList(),
      'Humidity (%)': history.map((e) => e['humidity'] ?? 0).toList(),
      'Gas raw': history.map((e) => e['gas_raw'] ?? 0).toList(),
      'Vibration': history.map((e) => e['vibration'] ?? 0).toList(),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Sensor Trends', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Live readings collected while this screen is open',
            style: TextStyle(fontSize: 10, color: Colors.black45)),
        const SizedBox(height: 12),
        for (final entry in series.entries) ...[
          Text(entry.key, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          SizedBox(height: 48, width: double.infinity,
              child: CustomPaint(painter: TrendChartPainter(entry.value))),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }
}

class SignalChartPainter extends CustomPainter {
  final List<double> values;
  SignalChartPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xFFE3E8EF)..strokeWidth = 0.7;
    for (int i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs() < 1 ? 1.0 : maxV - minV;
    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final x = i * size.width / (values.length - 1);
      final y = size.height - ((values[i] - minV) / range) * (size.height - 8) - 4;
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    final paint = Paint()..color = Colors.red..strokeWidth = 1.6..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant SignalChartPainter oldDelegate) => oldDelegate.values != values;
}

class TrendChartPainter extends CustomPainter {
  final List<double> values;
  TrendChartPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xFFE8EDF3)..strokeWidth = 0.7;
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), grid);
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs() < 0.001 ? 1.0 : maxV - minV;
    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final x = i * size.width / (values.length - 1);
      final y = size.height - ((values[i] - minV) / range) * (size.height - 6) - 3;
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    final paint = Paint()..color = const Color(0xFF2476D2)..strokeWidth = 1.8..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant TrendChartPainter oldDelegate) => oldDelegate.values != values;
}
