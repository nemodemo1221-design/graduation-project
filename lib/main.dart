import 'dart:async';

import 'package:flutter/material.dart';

import 'helmet_service.dart';
import 'services/ai_prediction_service.dart';
import 'services/ai_prediction_service_5.dart';
import 'theme/app_theme.dart';
import 'widgets/charts.dart';
import 'widgets/helmet_card.dart';
import 'widgets/telemetry_cards.dart';
import 'widgets/voice_panel.dart';

export 'widgets/ai_classification_5_card.dart';
export 'widgets/ai_classification_card.dart';
export 'widgets/charts.dart';
export 'widgets/helmet_card.dart';
export 'widgets/telemetry_cards.dart';
export 'widgets/voice_panel.dart';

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
      theme: buildSmartHelmetTheme(),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final AiPredictionService? aiService;
  final AiPredictionService5? ai5Service;

  const DashboardScreen({
    super.key,
    this.aiService,
    this.ai5Service,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  HelmetService? helmetService;
  late final AiPredictionService _aiService;
  late final bool _ownsAiService;
  AiPredictionState _aiState = const AiPredictionState.initializing();
  late final AiPredictionService5 _ai5Service;
  late final bool _ownsAi5Service;
  AiPrediction5State _ai5State = const AiPrediction5State.initializing();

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

  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();

    _ownsAiService = widget.aiService == null;
    _aiService = widget.aiService ?? AiPredictionService();
    _initializeAiService();

    _ownsAi5Service = widget.ai5Service == null;
    _ai5Service = widget.ai5Service ?? AiPredictionService5();
    _initializeAi5Service();

    discoverHelmet();

    // Refresh the rolling ECG window 5 times per second.
    // The ESP32 still samples ECG at 250 Hz; this only controls
    // how often Flutter receives and redraws the latest buffer.
    refreshTimer = Timer.periodic(
      const Duration(milliseconds: 500),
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

  Future<void> _initializeAiService() async {
    try {
      await _aiService.initialize();
      if (!mounted) return;

      final Map<String, dynamic>? latestData = helmetData;
      if (latestData != null && isOnline) {
        await _evaluateAiForData(latestData);
      } else {
        setState(() {
          _aiState = const AiPredictionState.waiting();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _aiState = AiPredictionState.error('Failed to load AI model: $error');
      });
    }
  }

  Future<void> _evaluateAiForData(Map<String, dynamic> data) async {
    if (data['status'] != 'online') {
      _aiService.clearLastPrediction();
      if (mounted && _aiState.status != AiPredictionStatus.error) {
        setState(() {
          _aiState = const AiPredictionState.waiting();
        });
      }
      return;
    }

    final AiPredictionState? nextState =
        await _aiService.evaluateSensorData(data);
    if (!mounted || nextState == null) return;

    // Ensure telemetry has not gone offline while inference was awaited.
    if (helmetData == null || !isOnline) {
      _aiService.clearLastPrediction();
      return;
    }

    setState(() {
      _aiState = nextState;
    });
  }

  Future<void> _initializeAi5Service() async {
    try {
      await _ai5Service.initialize();
      if (!mounted) return;

      final Map<String, dynamic>? latestData = helmetData;
      if (latestData != null && isOnline) {
        await _evaluateAi5ForData(latestData);
      } else {
        setState(() {
          _ai5State = const AiPrediction5State.waiting();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _ai5State = AiPrediction5State.error(
          'Failed to load 5-feature AI model: $error',
        );
      });
    }
  }

  Future<void> _evaluateAi5ForData(Map<String, dynamic> data) async {
    if (data['status'] != 'online') {
      _ai5Service.clearLastPrediction();
      if (mounted && _ai5State.status != AiPrediction5Status.error) {
        setState(() {
          _ai5State = const AiPrediction5State.waiting();
        });
      }
      return;
    }

    final AiPrediction5State? nextState =
        await _ai5Service.evaluateSensorData(data);
    if (!mounted || nextState == null) return;

    // Ensure telemetry has not gone offline while inference was awaited.
    if (helmetData == null || !isOnline) {
      _ai5Service.clearLastPrediction();
      return;
    }

    setState(() {
      _ai5State = nextState;
    });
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
        _aiService.clearLastPrediction();
        _ai5Service.clearLastPrediction();
        setState(() {
          discoveredIpAddress = helmet.ipAddress;
          discoveredHelmetId = helmet.deviceId;
          helmetService = HelmetService(ipAddress: helmet.ipAddress);
          helmetData = null;
          if (_aiState.status != AiPredictionStatus.error &&
              _aiState.status != AiPredictionStatus.initializing) {
            _aiState = const AiPredictionState.waiting();
          }
          if (_ai5State.status != AiPrediction5Status.error &&
              _ai5State.status != AiPrediction5Status.initializing) {
            _ai5State = const AiPrediction5State.waiting();
          }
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
      final Map<String, dynamic> data = await helmetService!.getHelmetData();

      if (!mounted) return;

      setState(() {
        helmetData = data;
        // Keep the slower environmental history at one point every 3 seconds.
        // ECG itself is refreshed more frequently above.
        final DateTime now = DateTime.now();
        if (lastHistorySampleAt == null ||
            now.difference(lastHistorySampleAt!) >=
                const Duration(seconds: 3)) {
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

      unawaited(_evaluateAiForData(data));
      unawaited(_evaluateAi5ForData(data));
    } catch (error) {
      if (!mounted) return;

      _aiService.clearLastPrediction();
      _ai5Service.clearLastPrediction();
      setState(() {
        helmetData = null;
        if (_aiState.status != AiPredictionStatus.error &&
            _aiState.status != AiPredictionStatus.initializing) {
          _aiState = const AiPredictionState.waiting();
        }
        if (_ai5State.status != AiPrediction5Status.error &&
            _ai5State.status != AiPrediction5Status.initializing) {
          _ai5State = const AiPrediction5State.waiting();
        }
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
    if (_ownsAiService) {
      _aiService.dispose();
    }
    if (_ownsAi5Service) {
      _ai5Service.dispose();
    }
    super.dispose();
  }

  bool get isOnline {
    return helmetData != null && helmetData!['status'] == 'online';
  }

  bool get hasAlarm {
    return helmetData?['alarm'] == true;
  }

  String _formatDataValue(String key, {int decimals = 2}) {
    final dynamic value = helmetData?[key];
    if (value is num) {
      return value.toStringAsFixed(decimals);
    }
    return '--';
  }

  double _numDataValue(String key) {
    final dynamic value = helmetData?[key];
    return value is num ? value.toDouble() : 0.0;
  }

  void _showDiagnosticsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.borderSubtle),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'System Diagnostics',
                  style: AppTextStyles.sectionTitle,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Live ESP32 discovery & telemetry link status',
                  style: AppTextStyles.subtitle,
                ),
                const SizedBox(height: 16),
                SystemStatusBanner(
                  isLoading: isLoading,
                  isOnline: isOnline,
                  ipAddress: discoveredIpAddress,
                ),
                const SizedBox(height: 12),
                _buildDiagnosticsDetails(),
                if (errorMessage != null && !isLoading) ...<Widget>[
                  const SizedBox(height: 12),
                  _buildErrorCard(errorMessage!),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String helmetId =
        helmetData?['device_id']?.toString() ?? (discoveredHelmetId ?? '');

    final int connectedCount = isOnline ? 1 : 0;
    final int offlineCount = isLoading ? 0 : (isOnline ? 0 : 1);
    final int activeAlerts = isOnline && hasAlarm ? 1 : 0;
    final int workersSafe = isOnline && !hasAlarm ? 1 : 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _buildTopHeader(helmetId),
            Expanded(
              child: IndexedStack(
                index: _currentTabIndex,
                children: <Widget>[
                  _buildOverviewTab(
                    helmetId: helmetId,
                    connectedCount: connectedCount,
                    activeAlerts: activeAlerts,
                    workersSafe: workersSafe,
                    offlineCount: offlineCount,
                  ),
                  _buildVitalsTab(),
                  _buildTrendsTab(),
                  _buildCommsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Widget _buildTopHeader(String helmetId) {
    final List<String> subtitles = <String>[
      'Monitor your workers safety',
      'Live cardiac & impact telemetry',
      'Environmental gauges & trends',
      'Voice intercom & link status',
    ];

    final Color bellDotColor = hasAlarm && isOnline
        ? AppColors.crimson
        : (isOnline
            ? AppColors.mint
            : (errorMessage != null ? AppColors.amber : AppColors.slate));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.mint.withValues(alpha: 0.25),
                  AppColors.surfaceElevated,
                ],
              ),
              border: Border.all(
                color: AppColors.mint.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            child: const Icon(
              Icons.health_and_safety_rounded,
              color: AppColors.mint,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Text(
                      'Smart Helmet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (isOnline && helmetId.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.mint.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          helmetId,
                          style: AppTextStyles.micro.copyWith(
                            color: AppColors.mint,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitles[_currentTabIndex],
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          InkWell(
            onTap: _showDiagnosticsSheet,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Icon(
                    hasAlarm && isOnline
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    color: AppColors.textPrimary,
                    size: 21,
                  ),
                  Positioned(
                    top: 9,
                    right: 10,
                    child: PulseDot(
                      color: bellDotColor,
                      size: 7,
                      animate: (hasAlarm && isOnline) || isOnline,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab({
    required String helmetId,
    required int connectedCount,
    required int activeAlerts,
    required int workersSafe,
    required int offlineCount,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          HeroHelmetCard(
            isLoading: isLoading,
            isOnline: isOnline,
            hasAlarm: hasAlarm,
            helmetId: helmetId,
            ipAddress: discoveredIpAddress,
            data: helmetData,
            onInspectTap: () => setState(() => _currentTabIndex = 1),
          ),
          const SizedBox(height: 16),
          QuickNavGrid(
            items: <QuickNavItem>[
              QuickNavItem(
                label: 'Vitals',
                icon: Icons.favorite_rounded,
                color: AppColors.crimson,
                onTap: () => setState(() => _currentTabIndex = 1),
              ),
              QuickNavItem(
                label: 'Sensors',
                icon: Icons.sensors_rounded,
                color: AppColors.cyan,
                onTap: () => setState(() => _currentTabIndex = 2),
              ),
              QuickNavItem(
                label: 'Trends',
                icon: Icons.show_chart_rounded,
                color: AppColors.amber,
                onTap: () => setState(() => _currentTabIndex = 2),
              ),
              QuickNavItem(
                label: 'Voice',
                icon: Icons.mic_rounded,
                color: AppColors.mint,
                onTap: () => setState(() => _currentTabIndex = 3),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Row(
            children: <Widget>[
              Text('Dashboard', style: AppTextStyles.sectionTitle),
              Spacer(),
              Text('Safety Overview', style: AppTextStyles.caption),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  title: 'Connected Helmets',
                  value: isLoading
                      ? '--'
                      : connectedCount.toString().padLeft(2, '0'),
                  icon: Icons.sensors_rounded,
                  color: AppColors.cyan,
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
                  color: AppColors.crimson,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  title: 'Workers Safe',
                  value: isLoading
                      ? '--'
                      : workersSafe.toString().padLeft(2, '0'),
                  icon: Icons.health_and_safety_rounded,
                  color: AppColors.mint,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  title: 'Offline Helmets',
                  value: isLoading
                      ? '--'
                      : offlineCount.toString().padLeft(2, '0'),
                  icon: Icons.wifi_off_rounded,
                  color: AppColors.slate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Helmets Overview',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 12),
          if (isLoading)
            const LoadingSkeletonCard()
          else if (isOnline)
            HelmetCard(
              helmetId: helmetId,
              data: helmetData!,
              isOnline: true,
              service: helmetService!,
              sensorHistory: sensorHistory,
              aiState: _aiState,
              ai5State: _ai5State,
            )
          else
            const OfflineRadarCard(),
          const SizedBox(height: 18),
          SystemStatusBanner(
            isLoading: isLoading,
            isOnline: isOnline,
            ipAddress: discoveredIpAddress,
            onTap: () => setState(() => _currentTabIndex = 3),
          ),
          if (errorMessage != null && !isLoading) ...<Widget>[
            const SizedBox(height: 12),
            _buildErrorCard(errorMessage!),
          ],
        ],
      ),
    );
  }

  Widget _buildVitalsTab() {
    if (isLoading) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: LoadingSkeletonCard(),
      );
    }

    if (!isOnline || helmetData == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            const OfflineRadarCard(
              title: 'Vitals Monitor Unavailable',
              subtitle: 'Connect a Smart Helmet to view live BPM and ECG.',
            ),
            if (errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              _buildErrorCard(errorMessage!),
            ],
          ],
        ),
      );
    }

    final bool mpuReady = helmetData!['mpu_ready'] == true;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AlarmBannerCard(alarm: hasAlarm),
          const SizedBox(height: 14),
          HeartMonitorPanel(data: helmetData!),
          const SizedBox(height: 20),
          const Text(
            'Motion & Impact Safety',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: SensorTile(
                  title: 'Vibration',
                  value: _formatDataValue('vibration'),
                  icon: Icons.vibration_rounded,
                  color: AppColors.violet,
                  subtitle: 'Impact telemetry',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SensorTile(
                  title: 'Gyro Magnitude',
                  value: _formatDataValue('gyro_magnitude'),
                  icon: Icons.screen_rotation_rounded,
                  color: AppColors.cyan,
                  subtitle: 'Motion vector',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SensorTile(
            title: 'MPU6050 Inertial Module',
            value: mpuReady ? 'READY' : 'ERROR',
            icon: Icons.memory_rounded,
            color: mpuReady ? AppColors.mint : AppColors.crimson,
            subtitle: mpuReady
                ? 'Accelerometer & gyroscope calibrated'
                : 'Check helmet inertial sensor wiring',
          ),
        ],
      ),
    );
  }

  Widget _buildTrendsTab() {
    final double temp = _numDataValue('temperature');
    final double hum = _numDataValue('humidity');
    final double gas = _numDataValue('gas_raw');
    final double vib = _numDataValue('vibration');
    final bool mpuReady = helmetData?['mpu_ready'] == true;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: AppDecorations.card(radius: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Text(
                      'Live Sensor Gauges',
                      style: AppTextStyles.cardTitle,
                    ),
                    const Spacer(),
                    StatusPill(
                      label: isOnline ? 'LIVE' : 'OFFLINE',
                      color: isOnline ? AppColors.mint : AppColors.slate,
                      animateDot: isOnline,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: CircularMetricGauge(
                        label: 'Temp',
                        valueText: isOnline
                            ? _formatDataValue('temperature', decimals: 1)
                            : '--',
                        unit: '°C',
                        progress: isOnline ? (temp / 60).clamp(0.06, 1.0) : 0,
                        color: AppColors.amber,
                      ),
                    ),
                    Expanded(
                      child: CircularMetricGauge(
                        label: 'Humidity',
                        valueText: isOnline
                            ? _formatDataValue('humidity', decimals: 0)
                            : '--',
                        unit: '%',
                        progress: isOnline ? (hum / 100).clamp(0.06, 1.0) : 0,
                        color: AppColors.cyan,
                      ),
                    ),
                    Expanded(
                      child: CircularMetricGauge(
                        label: 'Gas Raw',
                        valueText: isOnline
                            ? _formatDataValue('gas_raw', decimals: 0)
                            : '--',
                        unit: 'ADC',
                        progress: isOnline ? (gas / 1023).clamp(0.06, 1.0) : 0,                        color: AppColors.mint,
                      ),
                    ),
                    Expanded(
                      child: CircularMetricGauge(
                        label: 'Vibration',
                        valueText: isOnline
                            ? _formatDataValue('vibration', decimals: 1)
                            : '--',
                        unit: 'g',
                        progress: isOnline ? (vib / 10).clamp(0.06, 1.0) : 0,
                        color: AppColors.violet,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SensorHistoryChart(history: sensorHistory),
          const SizedBox(height: 18),
          const Text(
            'Detailed Readings',
            style: AppTextStyles.sectionTitle,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: SensorTile(
                  title: 'Temperature',
                  value: isOnline
                      ? '${_formatDataValue('temperature')} °C'
                      : '-- °C',
                  icon: Icons.thermostat_rounded,
                  color: AppColors.amber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SensorTile(
                  title: 'Humidity',
                  value: isOnline
                      ? '${_formatDataValue('humidity')} %'
                      : '-- %',
                  icon: Icons.water_drop_rounded,
                  color: AppColors.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: SensorTile(
                  title: 'Gas Raw',
                  value: isOnline
                      ? _formatDataValue('gas_raw', decimals: 0)
                      : '--',
                  icon: Icons.air_rounded,
                  color: AppColors.mint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SensorTile(
                  title: 'Vibration',
                  value: isOnline ? _formatDataValue('vibration') : '--',
                  icon: Icons.vibration_rounded,
                  color: AppColors.violet,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: SensorTile(
                  title: 'Gyro Magnitude',
                  value: isOnline ? _formatDataValue('gyro_magnitude') : '--',
                  icon: Icons.screen_rotation_rounded,
                  color: AppColors.slate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SensorTile(
                  title: 'MPU6050',
                  value: isOnline ? (mpuReady ? 'READY' : 'ERROR') : '--',
                  icon: Icons.memory_rounded,
                  color: !isOnline
                      ? AppColors.slate
                      : (mpuReady ? AppColors.mint : AppColors.crimson),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SensorTile(
            title: 'Acceleration Magnitude',
            value: isOnline ? _formatDataValue('acc_mag', decimals: 3) : '--',
            icon: Icons.speed_rounded,
            color: AppColors.violet,
            subtitle: 'm/s²',
          ),
        ],
      ),
    );
  }

  Widget _buildCommsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (helmetService != null)
            VoiceMessagePanel(service: helmetService!, isOnline: isOnline)
          else
            const OfflineRadarCard(
              title: 'Voice Intercom Standby',
              subtitle:
                  'Waiting to discover a Smart Helmet on Wi-Fi before sending audio.',
            ),
          const SizedBox(height: 16),
          SystemStatusBanner(
            isLoading: isLoading,
            isOnline: isOnline,
            ipAddress: discoveredIpAddress,
          ),
          const SizedBox(height: 14),
          _buildDiagnosticsDetails(),
          if (errorMessage != null && !isLoading) ...<Widget>[
            const SizedBox(height: 12),
            _buildErrorCard(errorMessage!),
          ],
        ],
      ),
    );
  }

  Widget _buildDiagnosticsDetails() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('Telemetry Link & Hardware', style: AppTextStyles.cardTitle),
          const SizedBox(height: 12),
          _diagRow('Helmet ID', discoveredHelmetId ?? 'Not discovered'),
          const Divider(height: 18),
          _diagRow('IP Address', discoveredIpAddress ?? '--'),
          const Divider(height: 18),
          _diagRow('Discovery Port', 'UDP 4211 (every 10s)'),
          const Divider(height: 18),
          _diagRow('Telemetry Poll', 'HTTP /data (every 200ms)'),
          const Divider(height: 18),
          _diagRow('Voice Channel', 'TCP Port 81 (16 kHz PCM)'),
          const Divider(height: 18),
          _diagRow(
            'History Buffer',
            '${sensorHistory.length} / 60 points (3s interval)',
          ),
        ],
      ),
    );
  }

  Widget _diagRow(String label, String value) {
    return Row(
      children: <Widget>[
        Text(label, style: AppTextStyles.caption),
        const Spacer(),
        Text(
          value,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontFeatures: AppTextStyles.tabular,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.card(
        radius: 16,
        borderColor: AppColors.crimson.withValues(alpha: 0.35),
        gradientColors: <Color>[
          AppColors.crimson.withValues(alpha: 0.14),
          const Color(0xFF0E131B),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.crimson,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Connection error: $message',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.crimson,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    const List<(IconData, IconData, String)> navItems =
        <(IconData, IconData, String)>[
      (Icons.dashboard_rounded, Icons.dashboard_outlined, 'Overview'),
      (Icons.favorite_rounded, Icons.favorite_border_rounded, 'Vitals'),
      (Icons.show_chart_rounded, Icons.show_chart_rounded, 'Trends'),
      (Icons.mic_rounded, Icons.mic_none_rounded, 'Voice'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.backgroundSecondary,
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: List<Widget>.generate(navItems.length, (index) {
              final bool active = _currentTabIndex == index;
              final (IconData activeIcon, IconData idleIcon, String label) =
                  navItems[index];

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _currentTabIndex = index),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 3,
                        width: active ? 24 : 0,
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: AppColors.mint,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: active
                              ? <BoxShadow>[
                                  BoxShadow(
                                    color:
                                        AppColors.mint.withValues(alpha: 0.55),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      Icon(
                        active ? activeIcon : idleIcon,
                        size: 22,
                        color: active ? AppColors.mint : AppColors.textMuted,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? AppColors.mint : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
