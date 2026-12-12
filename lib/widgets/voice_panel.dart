import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../helmet_service.dart';
import '../theme/app_theme.dart';
import 'telemetry_cards.dart';

/// Preserved public [VoiceMessagePanel] with dark tactical intercom UI.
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

class _VoiceMessagePanelState extends State<VoiceMessagePanel>
    with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _audioSubscription;
  final List<int> _audioBytes = [];
  Timer? _recordingTimer;
  int _seconds = 0;
  bool _isRecording = false;
  bool _isSending = false;
  bool _hasRecording = false;

  late final AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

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
      _waveController.repeat(reverse: true);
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
    _waveController.stop();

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
    _waveController.dispose();
    _recordingTimer?.cancel();
    _audioSubscription?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String time = '00:${_seconds.toString().padLeft(2, '0')} / 00:15';
    final Color accent = _isRecording
        ? AppColors.crimson
        : (_hasRecording ? AppColors.mint : AppColors.cyan);

    final String statusText = _isRecording
        ? 'Recording... $time'
        : (_hasRecording
            ? 'Recording ready to send'
            : 'Maximum recording time: 15 seconds');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10, bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(
        radius: 20,
        borderColor: accent.withValues(alpha: 0.28),
        gradientColors: <Color>[
          accent.withValues(alpha: 0.12),
          const Color(0xFF0E141D),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TintedIconBadge(
                icon: _isRecording ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                color: accent,
                size: 38,
                iconSize: 20,
                radius: 12,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Voice message to helmet',
                      style: AppTextStyles.cardTitle,
                    ),
                    SizedBox(height: 2),
                    Text(
                      '16 kHz Mono PCM • TCP Port 81',
                      style: AppTextStyles.micro,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWell,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                ),
                child: Text(
                  time,
                  style: AppTextStyles.micro.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: AppDecorations.innerWell(radius: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    PulseDot(
                      color: accent,
                      size: 7,
                      animate: _isRecording,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        statusText,
                        style: AppTextStyles.caption.copyWith(
                          color: _isRecording || _hasRecording
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    if (_isRecording) _buildWaveBars(accent),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: (_seconds / 15).clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (!widget.isOnline || _isSending)
                      ? null
                      : (_isRecording ? _stopRecording : _startRecording),
                  icon: Icon(
                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 19,
                  ),
                  label: Text(_isRecording ? 'Stop' : 'Record voice'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        _isRecording ? AppColors.crimson : AppColors.textPrimary,
                    disabledForegroundColor: AppColors.textMuted,
                    side: BorderSide(
                      color: (!widget.isOnline || _isSending)
                          ? AppColors.borderSubtle
                          : (_isRecording
                              ? AppColors.crimson.withValues(alpha: 0.65)
                              : AppColors.cyan.withValues(alpha: 0.45)),
                    ),
                    backgroundColor: _isRecording
                        ? AppColors.crimson.withValues(alpha: 0.12)
                        : AppColors.surfaceWell,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_hasRecording &&
                          !_isRecording &&
                          !_isSending &&
                          widget.isOnline)
                      ? _sendRecording
                      : null,
                  icon: _isSending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF04140E),
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(_isSending ? 'Sending...' : 'Send'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.mint,
                    foregroundColor: const Color(0xFF04140E),
                    disabledBackgroundColor:
                        Colors.white.withValues(alpha: 0.06),
                    disabledForegroundColor: AppColors.textMuted,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWaveBars(Color color) {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List<Widget>.generate(5, (index) {
            final double phase = (_waveController.value * math.pi) + index * 0.7;
            final double height = 6 + (math.sin(phase).abs() * 12);
            return Container(
              width: 3,
              height: height,
              margin: const EdgeInsets.only(left: 3),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
