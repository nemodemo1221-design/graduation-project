import 'dart:async';

import 'package:flutter/material.dart';

import 'helmet_service.dart';
import 'models/live_view_state.dart';
import 'models/sensor_snapshot.dart';
import 'screens/analysis_tab.dart';
import 'screens/home_tab.dart';
import 'screens/theme_tab.dart';
import 'services/ai_prediction_service.dart';
import 'services/ai_prediction_service_5.dart';
import 'services/esp32_ai_mapper.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'widgets/telemetry_cards.dart';

export 'widgets/ai_classification_card.dart';
export 'widgets/charts.dart';
export 'widgets/emergency_help_section.dart';
export 'widgets/environmental_alerts_section.dart';
export 'widgets/helmet_card.dart';
export 'widgets/helmind_ai_cards.dart';
export 'widgets/telemetry_cards.dart';
export 'widgets/voice_panel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final HelmindThemeController themeController = HelmindThemeController();
  await themeController.load();
  runApp(SmartHelmetApp(themeController: themeController));
}

class SmartHelmetApp extends StatefulWidget {
  final HelmindThemeController? themeController;

  const SmartHelmetApp({super.key, this.themeController});

  @override
  State<SmartHelmetApp> createState() => _SmartHelmetAppState();
}

class _SmartHelmetAppState extends State<SmartHelmetApp> {
  late final HelmindThemeController _themeController;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.themeController == null;
    _themeController = widget.themeController ?? HelmindThemeController();
    if (_ownsController) {
      _themeController.load();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeController,
      builder: (BuildContext context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'HELMIND',
          theme: buildHelmindTheme(_themeController.mode),
          home: DashboardScreen(themeController: _themeController),
        );
      },
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final HelmindThemeController? themeController;

  const DashboardScreen({
    super.key,
    this.themeController,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  HelmetService? helmetService;

  AiPredictionState _aiState = const AiPredictionState.waiting();
  AiPrediction5State _ai5State = const AiPrediction5State.waiting();

  late final HelmindThemeController _themeController;
  late final bool _ownsThemeController;

  Map<String, dynamic>? helmetData;

  final List<Map<String, double>> sensorHistory = [];
  final HelmindSensorHistory _analysisHistory = HelmindSensorHistory();

  late final ValueNotifier<HelmindLiveViewState> _liveNotifier;

  int _revision = 0;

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

  // Connection stability handling.
  int _consecutiveFetchFailures = 0;
  static const int _maxFetchFailures = 3;

  @override
  void initState() {
    super.initState();

    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ?? HelmindThemeController();

    if (_ownsThemeController) {
      _themeController.load();
    }

    _liveNotifier = ValueNotifier<HelmindLiveViewState>(
      _buildLiveSnapshot(),
    );

    discoverHelmet();

    // Refresh telemetry every 500 milliseconds.
    refreshTimer = Timer.periodic(
      const Duration(milliseconds: 500),
          (Timer timer) {
        getHelmetData();
      },
    );

    // Rediscover only when the helmet is offline.
    discoveryTimer = Timer.periodic(
      const Duration(seconds: 10),
          (Timer timer) {
        if (!isOnline && !isDiscovering) {
          discoverHelmet();
        }
      },
    );
  }

  HelmindLiveViewState _buildLiveSnapshot() {
    final String helmetId =
        helmetData?['device_id']?.toString() ??
            (discoveredHelmetId ?? '');

    return HelmindLiveViewState(
      isLoading: isLoading,
      isOnline: isOnline,
      hasAlarm: hasAlarm,
      helmetId: helmetId,
      ipAddress: discoveredIpAddress,
      errorMessage: errorMessage,
      helmetData: helmetData,
      helmetService: helmetService,
      ai7State: _aiState,
      ai5State: _ai5State,
      history: _analysisHistory,
      revision: _revision,
    );
  }

  void _syncLiveNotifier() {
    _revision++;
    _liveNotifier.value = _buildLiveSnapshot();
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

          _syncLiveNotifier();
        }

        return;
      }

      // This dashboard currently displays one helmet card.
      final DiscoveredHelmet helmet = helmets.first;

      final bool addressChanged =
          discoveredIpAddress != helmet.ipAddress ||
              discoveredHelmetId != helmet.deviceId;

      if (addressChanged) {
        _consecutiveFetchFailures = 0;

        if (discoveredHelmetId != null &&
            discoveredHelmetId != helmet.deviceId) {
          _analysisHistory.clear();
        }

        setState(() {
          discoveredIpAddress = helmet.ipAddress;
          discoveredHelmetId = helmet.deviceId;

          helmetService = HelmetService(
            ipAddress: helmet.ipAddress,
          );

          helmetData = null;

          _aiState = const AiPredictionState.waiting();
          _ai5State = const AiPrediction5State.waiting();

          isLoading = true;
          errorMessage = null;
        });

        _syncLiveNotifier();

        await getHelmetData();
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = 'Discovery error: $error';
        isLoading = false;
      });

      _syncLiveNotifier();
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

      // A successful request resets consecutive failures.
      _consecutiveFetchFailures = 0;

      final DateTime now = DateTime.now();

      final AiPredictionState nextAiState =
      Esp32AiMapper.mapToPredictionState(
        data,
        timestamp: now,
      );

      setState(() {
        helmetData = data;

        _aiState = nextAiState;
        _ai5State = const AiPrediction5State.waiting();

        // Keep environmental history at one point every 3 seconds.
        if (lastHistorySampleAt == null ||
            now.difference(lastHistorySampleAt!) >=
                const Duration(seconds: 3)) {
          sensorHistory.add({
            'temperature':
            (data['temperature'] as num?)?.toDouble() ?? 0,
            'humidity':
            (data['humidity'] as num?)?.toDouble() ?? 0,
            'gas_raw':
            (data['gas_raw'] as num?)?.toDouble() ?? 0,
            'vibration':
            (data['vibration'] as num?)?.toDouble() ?? 0,
          });

          if (sensorHistory.length > 60) {
            sensorHistory.removeAt(0);
          }

          lastHistorySampleAt = now;
        }

        _analysisHistory.recordIfDue(data, now: now);

        errorMessage = null;
        isLoading = false;
      });

      _syncLiveNotifier();
    } catch (error) {
      if (!mounted) return;

      _consecutiveFetchFailures++;

      debugPrint(
        '[HelmetConnection] HTTP failure '
            '$_consecutiveFetchFailures/$_maxFetchFailures: $error',
      );

      // Do not immediately mark the helmet offline.
      // Keep the last valid data during temporary HTTP failures.
      if (_consecutiveFetchFailures >= _maxFetchFailures) {
        setState(() {
          helmetData = null;

          _aiState = const AiPredictionState.waiting();
          _ai5State = const AiPrediction5State.waiting();

          errorMessage =
          'Connection lost. Retrying helmet connection...';

          isLoading = false;
        });

        _syncLiveNotifier();
      }
    } finally {
      isFetching = false;
    }
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    discoveryTimer?.cancel();

    _liveNotifier.dispose();

    if (_ownsThemeController) {
      _themeController.dispose();
    }

    super.dispose();
  }

  bool get isOnline {
    return helmetData != null &&
        helmetData!['status'] == 'online';
  }

  bool get hasAlarm {
    return helmetData?['alarm'] == true;
  }

  void _showDiagnosticsDialog() {
    final HelmindPalette palette = HelmindPalette.of(context);

    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: palette.border),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
          contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Connection Diagnostics',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'ESP32 discovery & telemetry link status',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: palette.cardDecoration(radius: 16),
                child: Column(
                  children: <Widget>[
                    _diagRow(
                      'Helmet ID',
                      discoveredHelmetId ?? 'Not discovered',
                      palette,
                    ),
                    Divider(height: 16, color: palette.border),
                    _diagRow(
                      'IP Address',
                      discoveredIpAddress ?? '--',
                      palette,
                    ),
                    Divider(height: 16, color: palette.border),
                    _diagRow(
                      'Discovery Port',
                      'UDP 4211 (10s)',
                      palette,
                    ),
                    Divider(height: 16, color: palette.border),
                    _diagRow(
                      'Telemetry Poll',
                      'HTTP /data (500ms)',
                      palette,
                    ),
                    Divider(height: 16, color: palette.border),
                    _diagRow(
                      'Voice Channel',
                      'TCP Port 81',
                      palette,
                    ),
                    Divider(height: 16, color: palette.border),
                    _diagRow(
                      'HTTP Failures',
                      '$_consecutiveFetchFailures/$_maxFetchFailures',
                      palette,
                    ),
                  ],
                ),
              ),
              if (errorMessage != null && !isLoading) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: palette.red.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    errorMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.red,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Close',
                style: TextStyle(
                  color: palette.primaryAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _diagRow(
      String label,
      String value,
      HelmindPalette palette,
      ) {
    return Row(
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: palette.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
            fontFeatures: AppTextStyles.tabular,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final HelmindPalette palette = HelmindPalette.of(context);

    final HelmindLiveViewState liveSnapshot =
    _buildLiveSnapshot();

    return Scaffold(
      backgroundColor: palette.background,
      body: Container(
        decoration: palette.isAi
            ? BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              palette.backgroundAccent,
              palette.background,
            ],
          ),
        )
            : null,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              _buildTopHeader(
                liveSnapshot.helmetId,
                palette,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey<int>(_currentTabIndex),
                    child: switch (_currentTabIndex) {
                      0 => HomeTab(state: liveSnapshot),
                      1 => ThemeTab(controller: _themeController),
                      _ => AnalysisTab(liveState: _liveNotifier),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNavBar(palette),
    );
  }

  Widget _buildTopHeader(
      String helmetId,
      HelmindPalette palette,
      ) {
    const List<String> subtitles = <String>[
      'Smart Helmet safety & AI dashboard',
      'Customize visual theme',
      'Inline helmet telemetry & sensor charts',
    ];

    final Color statusDotColor = hasAlarm && isOnline
        ? palette.red
        : (isOnline
        ? palette.green
        : (errorMessage != null
        ? palette.yellow
        : palette.textMuted));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.border,
                width: 1,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: palette.shadowColor,
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.health_and_safety_outlined,
              color: palette.primaryAccent,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'HELMIND',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                        color: palette.textPrimary,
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
                          color: palette.green.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          helmetId,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: palette.green,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitles[_currentTabIndex],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: _showDiagnosticsDialog,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 42,
              height: 42,
              decoration: palette.cardDecoration(radius: 14),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Icon(
                    hasAlarm && isOnline
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    color: palette.textPrimary,
                    size: 21,
                  ),
                  Positioned(
                    top: 9,
                    right: 10,
                    child: PulseDot(
                      color: statusDotColor,
                      size: 7,
                      animate: isOnline,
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

  Widget _buildBottomNavBar(HelmindPalette palette) {
    const List<(IconData, IconData, String)> navItems =
    <(IconData, IconData, String)>[
      (
      Icons.home_rounded,
      Icons.home_outlined,
      'Home',
      ),
      (
      Icons.palette_rounded,
      Icons.palette_outlined,
      'Theme',
      ),
      (
      Icons.analytics_rounded,
      Icons.analytics_outlined,
      'Analysis',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: palette.navBarBg,
        border: Border(
          top: BorderSide(
            color: palette.border,
            width: 1,
          ),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 8,
          ),
          child: Row(
            children: List<Widget>.generate(
              navItems.length,
                  (int index) {
                final bool active = _currentTabIndex == index;

                final (
                IconData activeIcon,
                IconData idleIcon,
                String label
                ) = navItems[index];

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _currentTabIndex = index;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? palette.navSelectedBg
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: active && palette.isAi
                            ? Border.all(
                          color: palette.primaryAccent
                              .withValues(alpha: 0.45),
                        )
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            active ? activeIcon : idleIcon,
                            size: 22,
                            color: active
                                ? palette.primaryAccent
                                : palette.textMuted,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: active
                                  ? palette.primaryAccent
                                  : palette.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}