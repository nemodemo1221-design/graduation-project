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
    final HelmindPalette? themePalette =
        Theme.of(context).extension<HelmindPalette>();
    final HelmindPalette palette = themePalette ?? HelmindPalette.dark;

    final String time = '00:${_seconds.toString().padLeft(2, '0')} / 00:15';
    final Color accent = _isRecording
        ? palette.red
        : (_hasRecording ? palette.green : palette.primaryAccent);

    final String statusText = _isRecording
        ? 'Recording... $time'
        : (_hasRecording
            ? 'Recording ready to send'
            : 'Maximum recording time: 15 seconds');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      padding: const EdgeInsets.all(16),
      decoration: palette.cardDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  _isRecording ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                  color: accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Voice message to helmet',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '16 kHz Mono PCM • TCP Port 81',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: palette.surfaceWell,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  time,
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceWell,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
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
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _isRecording || _hasRecording
                              ? palette.textPrimary
                              : palette.textSecondary,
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
                    backgroundColor: palette.isLight
                        ? const Color(0xFFE6EAF2)
                        : Colors.white.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (!widget.isOnline || _isSending)
                      ? null
                      : (_isRecording ? _stopRecording : _startRecording),
                  icon: Icon(
                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 18,
                  ),
                  label: Text(_isRecording ? 'Stop' : 'Record voice'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        _isRecording ? palette.red : palette.textPrimary,
                    disabledForegroundColor: palette.textMuted,
                    side: BorderSide(
                      color: _isRecording
                          ? palette.red.withValues(alpha: 0.55)
                          : palette.borderStrong,
                    ),
                    backgroundColor: palette.surfaceWell,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 17),
                  label: Text(_isSending ? 'Sending...' : 'Send'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.primaryAccent,
                    foregroundColor: palette.isLight
                        ? Colors.white
                        : const Color(0xFF04101B),
                    disabledBackgroundColor: palette.surfaceWell,
                    disabledForegroundColor: palette.textMuted,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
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
