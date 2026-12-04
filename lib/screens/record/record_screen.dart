import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../config/app_config.dart';
import '../../config/build_features.dart';
import '../../controllers/recording_status_controller.dart';
import '../../models/broadcast_audio_debug_report.dart';
import '../../models/recording_preset.dart';
import '../../services/ad_service.dart';
import '../../services/recording_preference_service.dart';
import '../../services/recording_service.dart';
import '../../services/replaykit_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_design.dart';
import '../../theme/app_palette.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/appearance_sheet.dart';
import '../../widgets/premium_ui.dart';
import '../../widgets/vault_screen_header.dart';
import '../../widgets/broadcast_stop_help_dialog.dart';
import '../../widgets/recording_countdown_overlay.dart';
import '../../widgets/recording_help_dialog.dart';
import '../../widgets/recording_session_summary.dart';
import 'broadcast_audio_debug_panel.dart';

class RecordScreen extends StatefulWidget {
  const RecordScreen({
    super.key,
    this.onRecordingSaved,
    this.onOpenLibrary,
    this.onOpenPrivacy,
    this.onOpenStudio,
    this.isTabActive = true,
  });

  final VoidCallback? onRecordingSaved;
  final VoidCallback? onOpenLibrary;
  final VoidCallback? onOpenPrivacy;
  final VoidCallback? onOpenStudio;
  final bool isTabActive;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> with WidgetsBindingObserver {
  final RecordingService _recordingService = RecordingService();
  final ReplayKitService _replayKitService = ReplayKitService();
  bool _isRecording = false;
  bool _appOnlyRecording = false;
  bool _broadcastActive = false;
  bool _replayKitAvailable = false;
  bool _isSimulator = false;
  String _statusText = 'Ready to record';
  Timer? _broadcastStatusTimer;
  Timer? _elapsedTimer;
  Duration _elapsed = Duration.zero;
  DateTime? _recordingStartedAt;
  String _previousBroadcastStatus = 'idle';
  BroadcastAudioTestMode _broadcastAudioMode = BroadcastAudioTestMode.micOnly;
  RecordingPreset _preset = RecordingPreset.standard;
  int _countdownSeconds = 3;
  bool _privacyPromptEnabled = true;
  bool _inAppMicEnabled = true;
  bool _hevcAvailable = false;
  bool _startingBroadcast = false;

  bool get _showBroadcastDebugTools => BuildFeatures.showBroadcastAudioDebugTools;

  /// Release uses micOnly (confirmed working). Developer tools can override for testing.
  BroadcastAudioTestMode get _activeBroadcastAudioMode {
    if (_showBroadcastDebugTools) {
      return _broadcastAudioMode;
    }
    return BroadcastAudioTestMode.micOnly;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPreferences());
    _checkRuntime();
    // Keep polling even when another tab is selected so leaving the Record
    // tab (or backgrounding) does not drop broadcast status tracking.
    _startBroadcastStatusSync();
    if (Platform.isIOS) {
      unawaited(_applyBroadcastAudioModeToNative());
    }
  }

  Future<void> _loadPreferences() async {
    final preset = await RecordingPreferenceService.loadPreset();
    final countdown = await RecordingPreferenceService.loadCountdownSeconds();
    final privacyPrompt =
        await RecordingPreferenceService.loadPostRecordPrivacyPrompt();
    final mic = await RecordingPreferenceService.loadInAppMicEnabled();
    final hevc = Platform.isIOS
        ? await _replayKitService.isHEVCEncodeAvailable()
        : false;
    if (!mounted) return;
    setState(() {
      _preset = preset;
      _countdownSeconds = countdown;
      _privacyPromptEnabled = privacyPrompt;
      _inAppMicEnabled = mic;
      _hevcAvailable = hevc;
    });
    await _replayKitService.setBroadcastQualityPreset(
      preset,
      preferHEVC: preset.preferHEVC,
    );
    await _replayKitService.setInAppMicrophoneEnabled(mic);
  }

  Future<void> _selectPreset(RecordingPreset preset) async {
    setState(() => _preset = preset);
    await RecordingPreferenceService.savePreset(preset);
    await _replayKitService.setBroadcastQualityPreset(
      preset,
      preferHEVC: preset.preferHEVC,
    );
  }

  Future<void> _cycleCountdown() async {
    final next = switch (_countdownSeconds) {
      0 => 3,
      3 => 5,
      _ => 0,
    };
    setState(() => _countdownSeconds = next);
    await RecordingPreferenceService.saveCountdownSeconds(next);
  }

  @override
  void didUpdateWidget(covariant RecordScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isTabActive == widget.isTabActive) return;
    if (widget.isTabActive) {
      unawaited(_syncBroadcastStatus());
    }
  }

  Future<void> _applyBroadcastAudioModeToNative() async {
    await _replayKitService.setBroadcastAudioMode(_activeBroadcastAudioMode);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _broadcastStatusTimer?.cancel();
    _elapsedTimer?.cancel();
    // Never clear an active broadcast indicator — system capture must keep
    // running after the Record tab (or app UI) is torn down.
    if (!_broadcastActive) {
      recordingStatusController.clear();
    }
    super.dispose();
  }

  void _syncElapsedTimer({required bool isActive}) {
    if (isActive) {
      _recordingStartedAt ??= DateTime.now();
      _elapsedTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _recordingStartedAt == null) return;
        setState(() {
          _elapsed = DateTime.now().difference(_recordingStartedAt!);
        });
      });
      return;
    }
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _recordingStartedAt = null;
    if (_elapsed != Duration.zero) {
      _elapsed = Duration.zero;
    }
  }

  static String _formatElapsed(Duration elapsed) {
    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  void _publishGlobalRecordingStatus() {
    final isActive = _isRecording || _broadcastActive;
    // Elapsed timer tracks real capture only — not the broadcast picker.
    _syncElapsedTimer(isActive: _isRecording);
    recordingStatusController.update(
      isActive: isActive,
      isRecording: _isRecording,
      broadcastActive: _broadcastActive,
      appOnlyRecording: _appOnlyRecording,
      statusLabel: _statusText,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_importPendingRecordingOnResume());
        unawaited(_syncBroadcastStatus());
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // Only when truly backgrounded — not on transient `inactive` (Control
        // Center, permission sheets). In-app capture cannot continue outside
        // Leave this app; full-device broadcast must keep running.
        if (_appOnlyRecording) {
          unawaited(_stopInAppRecordingBecauseLeftApp());
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _stopInAppRecordingBecauseLeftApp() async {
    if (!_appOnlyRecording) return;
    final result = await _recordingService.stopAppOnlyRecording();
    if (!mounted) return;
    setState(() {
      _appOnlyRecording = false;
      _isRecording = false;
      _statusText = result.success
          ? 'In-app clip saved — use Start Recording to capture outside the app'
          : 'Ready to record';
    });
    _publishGlobalRecordingStatus();
    if (result.success) {
      widget.onRecordingSaved?.call();
    }
  }

  Future<void> _importPendingRecordingOnResume() async {
    final info = await _replayKitService.getBroadcastInfo();
    if (info.status != 'saved_to_container' &&
        info.status != 'saved' &&
        info.status != 'error') {
      return;
    }
    final imported = await _replayKitService.importPendingBroadcastRecording();
    if (!mounted) return;
    if (imported) {
      widget.onRecordingSaved?.call();
      await _replayKitService.setBroadcastStatus('idle');
      if (mounted) {
        await _showSessionSummary();
      }
    }
    if (_showBroadcastDebugTools) {
      await _showBroadcastAudioDebugReport();
    }
  }

  Future<void> _showSessionSummary() async {
    final report = await _replayKitService.getBroadcastQualityReport();
    if (!mounted) return;
    final action = await showRecordingSessionSummary(
      context,
      report: report,
      offerPrivacyReview: _privacyPromptEnabled,
    );
    if (!mounted) return;
    switch (action) {
      case RecordingSessionAction.openClips:
        widget.onOpenLibrary?.call();
      case RecordingSessionAction.reviewPrivacy:
        widget.onOpenPrivacy?.call();
      case RecordingSessionAction.done:
      case null:
        break;
    }
  }

  Future<void> _checkRuntime() async {
    if (!Platform.isIOS) return;
    final isSimulator = await _replayKitService.isSimulator();
    final available = await _replayKitService.isAvailable();
    if (!mounted) return;
    setState(() {
      _isSimulator = isSimulator;
      _replayKitAvailable = available && !isSimulator;
      if (isSimulator) {
        // Keep short: chip sits inside the capture ring (tight on SE).
        _statusText = 'Use physical iPhone';
      }
    });
  }

  void _startBroadcastStatusSync() {
    if (!Platform.isIOS) return;
    _broadcastStatusTimer?.cancel();
    _broadcastStatusTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncBroadcastStatus(),
    );
  }

  Future<void> _syncBroadcastStatus() async {
    if (!Platform.isIOS) return;
    final info = await _replayKitService.getBroadcastInfo();
    if (!mounted) return;

    var isRecording = _appOnlyRecording;
    var broadcastActive = info.isBroadcastActive;
    var text = _statusText;

    switch (info.status) {
      case 'recording':
        isRecording = true;
        broadcastActive = true;
        text = 'Capturing clip…';
        break;
      case 'paused':
        isRecording = true;
        broadcastActive = true;
        text = 'Broadcast paused';
        break;
      case 'saving':
        isRecording = true;
        broadcastActive = true;
        text = 'Saving recording…';
        break;
      case 'requested':
        isRecording = false;
        broadcastActive = true;
        text = 'Confirm broadcast in Apple’s picker';
        break;
      case 'saved':
      case 'saved_to_container':
        isRecording = false;
        broadcastActive = false;
        text = 'Saved to Photos';
        if (_previousBroadcastStatus != 'saved' &&
            _previousBroadcastStatus != 'saved_to_container') {
          await _handleRecordingSaved();
        }
        break;
      case 'error':
        isRecording = false;
        broadcastActive = false;
        text = info.lastError ?? 'Recording failed';
        if (_showBroadcastDebugTools && _previousBroadcastStatus != 'error') {
          unawaited(_showBroadcastAudioDebugReport());
        }
        break;
      case 'stopped':
        isRecording = false;
        broadcastActive = false;
        text = 'Broadcast stopped';
        break;
      default:
        if (_appOnlyRecording) {
          isRecording = true;
          text = 'Recording in-app only…';
        } else if (!broadcastActive) {
          text = 'Ready to record';
        }
    }

    if (info.shouldRefreshVideos) {
      final consumed = await _replayKitService.consumeVideosRefreshFlag();
      if (consumed && mounted) {
        widget.onRecordingSaved?.call();
      }
    }

    _previousBroadcastStatus = info.status;

    if (isRecording != _isRecording ||
        broadcastActive != _broadcastActive ||
        text != _statusText) {
      setState(() {
        _isRecording = isRecording;
        _broadcastActive = broadcastActive;
        _statusText = text;
      });
    }

    // Count elapsed only while capturing (not while Apple’s picker is open).
    _syncElapsedTimer(isActive: isRecording);
    recordingStatusController.update(
      isActive: isRecording || broadcastActive,
      isRecording: isRecording,
      broadcastActive: broadcastActive,
      appOnlyRecording: _appOnlyRecording,
      statusLabel: text,
    );
  }

  Future<void> _handleRecordingSaved() async {
    if (!mounted) return;

    final imported = await _replayKitService.importPendingBroadcastRecording();
    if (!mounted) return;

    if (imported) {
      widget.onRecordingSaved?.call();
      await _replayKitService.consumeVideosRefreshFlag();
      await _replayKitService.setBroadcastStatus('idle');
    }

    if (!mounted) return;
    if (_showBroadcastDebugTools) {
      await _showBroadcastAudioDebugReport();
    }

    if (!mounted) return;
    if (imported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clip saved to Photos. Check the Clips tab.')),
      );
    }
  }

  Future<void> _showBroadcastAudioDebugReport() async {
    if (!_showBroadcastDebugTools || !Platform.isIOS || !mounted) return;
    final report = await _replayKitService.getBroadcastAudioDebugReport();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Broadcast audio debug'),
        content: SingleChildScrollView(
          child: SelectableText(
            '${report.summaryText}\nDiagnosis: ${report.diagnosisHint}',
            style: const TextStyle(fontFamily: 'Menlo', fontSize: 12, height: 1.35),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _onBroadcastAudioModeChanged(BroadcastAudioTestMode mode) async {
    setState(() => _broadcastAudioMode = mode);
    await _replayKitService.setBroadcastAudioMode(mode);
  }

  Future<void> _showRecordingHelp() async {
    await showRecordingHelpDialog(context, isSimulator: _isSimulator);
  }

  Future<void> _showAppSettingsPrompt() async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Permission Required'),
          content: const Text(
            'Please allow Photos access to save recordings. You can enable it from app settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                PhotoManager.openSetting();
              },
              child: const Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showBroadcastStopHelp() async {
    await showBroadcastStopHelpDialog(context);
  }

  Future<void> _startFullDeviceRecording() async {
    if (_startingBroadcast) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start screen recording'),
        content: Text(
          'Quality: ${_preset.label}\n'
          '${_preset.subtitle}\n\n'
          'Full-device capture continues after you leave '
          '${AppConfig.appDisplayName} (home screen, other apps). Stop only '
          'from the red status bar or Control Center, then reopen '
          '${AppConfig.appDisplayName} to import.\n\n'
          'Next steps:\n'
          '1. Countdown (if enabled), then Apple’s broadcast menu.\n'
          '2. Turn Microphone ON if you need voice.\n'
          '3. Select ${AppConfig.appDisplayName} → Start Broadcast.\n'
          '4. You can leave this app — recording keeps going.\n\n'
          'App audio: enable Microphone in Apple’s sheet for voice. '
          'System/app audio mixing is limited by ReplayKit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Start Recording'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Rewarded ad for "Record": runs before the countdown / Apple's broadcast
    // picker, only on the START path (never when stopping). Fail-open.
    await AdService.instance.rewarded('record_start');
    if (!mounted) return;

    final countdownOk = await showRecordingCountdown(
      context,
      seconds: _countdownSeconds,
    );
    if (!countdownOk || !mounted) return;

    setState(() => _startingBroadcast = true);
    try {
      await _replayKitService.setBroadcastAudioMode(_activeBroadcastAudioMode);
      final result = await _recordingService.startFullDeviceRecording(
        preset: _preset,
      );
      if (!mounted) return;
      if (result.success) {
        setState(() => _statusText = 'Confirm broadcast in Apple’s picker');
        unawaited(_syncBroadcastStatus());
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? 'Could not open broadcast picker.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _startingBroadcast = false);
    }
  }

  Future<void> _toggleRecording() async {
    if (Platform.isIOS) {
      final isSimulator = await _replayKitService.isSimulator();
      if (!mounted) return;
      if (isSimulator) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Creating a clip requires a physical iPhone. It does not work in the iOS Simulator.',
            ),
            duration: Duration(seconds: 4),
          ),
        );
        return;
      }

      if (_broadcastActive || (_isRecording && !_appOnlyRecording)) {
        await _showBroadcastStopHelp();
        return;
      }

      if (_appOnlyRecording) {
        final result = await _recordingService.stopAppOnlyRecording();
        if (!mounted) return;
        if (result.success) {
          setState(() {
            _appOnlyRecording = false;
            _isRecording = false;
            _statusText = 'Saved to Photos';
          });
          _publishGlobalRecordingStatus();
          widget.onRecordingSaved?.call();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('In-app recording saved to Photos.')),
          );
        } else {
          setState(() {
            _appOnlyRecording = false;
            _isRecording = false;
            _statusText = 'Ready to record';
          });
          _publishGlobalRecordingStatus();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result.error ?? 'Failed to stop recording.')),
          );
        }
        return;
      }

      final hasAccess = await _recordingService.requestMediaPermissions();
      if (!mounted) return;
      if (!hasAccess) {
        await _showAppSettingsPrompt();
        return;
      }

      await _startFullDeviceRecording();
      return;
    }

    if (_isRecording) {
      final result = await _recordingService.stop();
      if (!mounted) return;

      if (result.success) {
        setState(() {
          _isRecording = false;
          _statusText = 'Saved to Photos';
        });
        _publishGlobalRecordingStatus();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recording saved to Photos.')),
        );
      } else {
        setState(() {
          _isRecording = false;
          _statusText = 'Ready to record';
        });
        _publishGlobalRecordingStatus();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Failed to stop capture.')),
        );
      }
      return;
    }

    final hasAccess = await _recordingService.requestMediaPermissions();
    if (!mounted) return;
    if (!hasAccess) {
      await _showAppSettingsPrompt();
      return;
    }

    final result = await _recordingService.start();
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _isRecording = true;
        _statusText = 'Recording...';
      });
      _publishGlobalRecordingStatus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not start recording.')),
      );
    }
  }

  Future<void> _startAppOnlyRecording() async {
    final isSimulator = await _replayKitService.isSimulator();
    if (!mounted) return;
    if (isSimulator) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('In-app recording requires a physical iPhone.'),
        ),
      );
      return;
    }

    if (_broadcastActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stop the broadcast before starting in-app recording.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('In-app capture only'),
        content: Text(
          'In-app recording captures ${AppConfig.appDisplayName} only and '
          'stops when you leave the app.\n\n'
          'To record your home screen and other apps, cancel and tap '
          'Start Recording (full-device broadcast) instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Record in-app'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Rewarded ad for "Record" (in-app start). Fail-open, start path only.
    await AdService.instance.rewarded('record_start_in_app');
    if (!mounted) return;

    final hasAccess = await _recordingService.requestMediaPermissions();
    if (!mounted) return;
    if (!hasAccess) {
      await _showAppSettingsPrompt();
      return;
    }

    final result = await _recordingService.startAppOnlyRecording();
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _appOnlyRecording = true;
        _isRecording = true;
        _statusText = 'Recording in-app only…';
      });
      _publishGlobalRecordingStatus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not start in-app recording.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isActive = _isRecording || _broadcastActive;
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;

    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          VaultScreenHeader(
            title: 'Record',
            subtitle: 'Professional screen capture · real quality presets',
            trailing: [
              VaultIconAction(
                icon: Icons.palette_outlined,
                tooltip: 'Appearance',
                onPressed: () => showAppearanceSheet(context),
              ),
              const SizedBox(width: 6),
              VaultIconAction(
                icon: Icons.help_outline,
                tooltip: 'Help',
                onPressed: _showRecordingHelp,
              ),
            ],
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Scale the capture ring to available height so short phones
                // (e.g. iPhone SE) do not force a Column overflow.
                final ringSize = (constraints.maxHeight * 0.32)
                    .clamp(128.0, 220.0)
                    .toDouble();
                final ringGap = (constraints.maxHeight * 0.02)
                    .clamp(8.0, 20.0)
                    .toDouble();

                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.only(bottom: keyboardInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isSimulator)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: palette.simulatorBannerBg,
                                borderRadius:
                                    BorderRadius.circular(AppDesign.radiusSm),
                                border: Border.all(
                                  color:
                                      palette.accent.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                'Simulator detected — use a physical iPhone to record.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'QUALITY',
                                style: AppDesign.sectionLabel(palette.accent),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: RecordingPreset.values.map((preset) {
                                  final selected = _preset == preset;
                                  return FilterChip(
                                    selected: selected,
                                    showCheckmark: false,
                                    avatar: Icon(
                                      preset.icon,
                                      size: 16,
                                      color: selected
                                          ? Colors.white
                                          : palette.accent,
                                    ),
                                    label: Text(preset.label),
                                    selectedColor: palette.accent,
                                    backgroundColor: palette.elevated,
                                    labelStyle: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : palette.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    onSelected: isActive
                                        ? null
                                        : (_) =>
                                            unawaited(_selectPreset(preset)),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _preset.subtitle +
                                    (_preset.preferHEVC && _hevcAvailable
                                        ? ' · HEVC supported on this device'
                                        : _preset.preferHEVC
                                            ? ' · HEVC unavailable — H.264 fallback'
                                            : ''),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: ringGap),
                        Center(
                          child: _CaptureStatusRing(
                            size: ringSize,
                            isActive: isActive,
                            isRecording: _isRecording,
                            statusText: _statusText,
                            broadcastActive: _broadcastActive,
                            elapsedLabel:
                                isActive ? _formatElapsed(_elapsed) : null,
                          ),
                        ),
                        SizedBox(height: ringGap),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (widget.onOpenStudio != null)
                                QuickActionChip(
                                  icon: Icons.auto_fix_high,
                                  label: 'Studio',
                                  onTap: widget.onOpenStudio!,
                                ),
                              if (widget.onOpenPrivacy != null)
                                QuickActionChip(
                                  icon: Icons.shield_rounded,
                                  label: 'Privacy Shield',
                                  onTap: widget.onOpenPrivacy!,
                                ),
                              if (widget.onOpenLibrary != null)
                                QuickActionChip(
                                  icon: Icons.collections_bookmark_outlined,
                                  label: 'Recent Clips',
                                  onTap: widget.onOpenLibrary!,
                                ),
                              QuickActionChip(
                                icon: Icons.timer_outlined,
                                label: _countdownSeconds == 0
                                    ? 'Countdown Off'
                                    : 'Countdown ${_countdownSeconds}s',
                                onTap: () => unawaited(_cycleCountdown()),
                              ),
                            ],
                          ),
                        ),
                        if (Platform.isIOS && _broadcastActive)
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child: BroadcastActiveBanner(
                              onHowToStop: _showBroadcastStopHelp,
                            ),
                          ),
                        if (_showBroadcastDebugTools &&
                            _replayKitAvailable) ...[
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            child: BroadcastAudioDebugPanel(
                              selectedMode: _broadcastAudioMode,
                              enabled:
                                  !_broadcastActive && !_appOnlyRecording,
                              onModeChanged: _onBroadcastAudioModeChanged,
                              onViewReport: () => unawaited(
                                _showBroadcastAudioDebugReport(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        // Push controls to the bottom when there is spare height;
                        // on short screens the scroll view grows past minHeight.
                        SizedBox(height: ringGap),
                        _buildRecordingControls(palette),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingControls(AppPalette palette) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppDesign.radiusLg),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.cardShadow,
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _statusText,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _broadcastActive
                ? 'Continues outside the app · Stop via status bar / Control Center'
                : _appOnlyRecording
                    ? 'In-app only — leaves the app ends this capture'
                    : 'Full-device broadcast continues after you leave · Countdown: ${_countdownSeconds == 0 ? 'Off' : '${_countdownSeconds}s'}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              'In-app microphone',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            subtitle: Text(
              'Applies to in-app capture only — not Apple’s broadcast sheet',
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
            value: _inAppMicEnabled,
            activeThumbColor: palette.accent,
            onChanged: (_broadcastActive || _appOnlyRecording)
                ? null
                : (value) async {
                    setState(() => _inAppMicEnabled = value);
                    await RecordingPreferenceService.saveInAppMicEnabled(
                      value,
                    );
                    await _replayKitService.setInAppMicrophoneEnabled(value);
                  },
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSimulator || _startingBroadcast
                  ? null
                  : () {
                      if (_broadcastActive ||
                          (_isRecording && !_appOnlyRecording)) {
                        _showBroadcastStopHelp();
                      } else if (_appOnlyRecording) {
                        unawaited(_toggleRecording());
                      } else {
                        unawaited(_startFullDeviceRecording());
                      }
                    },
              icon: Icon(
                (_broadcastActive || _isRecording)
                    ? Icons.stop_rounded
                    : Icons.fiber_manual_record,
              ),
              label: Text(
                (_broadcastActive || (_isRecording && !_appOnlyRecording))
                    ? 'How to stop'
                    : _appOnlyRecording
                        ? 'Stop in-app recording'
                        : 'Start Recording',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_replayKitAvailable)
                _DockIcon(
                  icon: Icons.smartphone_rounded,
                  label: 'In-app',
                  enabled: !_broadcastActive && !_appOnlyRecording,
                  onTap: (_broadcastActive || _appOnlyRecording)
                      ? null
                      : () => unawaited(_startAppOnlyRecording()),
                ),
              const SizedBox(width: 28),
              _DockIcon(
                icon: Icons.lightbulb_outline,
                label: 'Tips',
                onTap: _showRecordingHelp,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaptureStatusRing extends StatefulWidget {
  const _CaptureStatusRing({
    required this.isActive,
    required this.isRecording,
    required this.statusText,
    required this.broadcastActive,
    this.elapsedLabel,
    this.size = 220,
  });

  final bool isActive;
  final bool isRecording;
  final String statusText;
  final bool broadcastActive;
  final String? elapsedLabel;
  final double size;

  @override
  State<_CaptureStatusRing> createState() => _CaptureStatusRingState();
}

class _CaptureStatusRingState extends State<_CaptureStatusRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _iconPulse;

  @override
  void initState() {
    super.initState();
    _iconPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _syncIconPulse();
  }

  @override
  void didUpdateWidget(covariant _CaptureStatusRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncIconPulse();
    }
  }

  void _syncIconPulse() {
    if (widget.isActive) {
      _iconPulse.repeat(reverse: true);
    } else {
      _iconPulse.stop();
      _iconPulse.value = 1;
    }
  }

  @override
  void dispose() {
    _iconPulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ringColor =
        widget.isActive ? AppColors.greenAccent : palette.accent;
    final iconColor =
        widget.isActive ? AppColors.greenAccent : palette.accent;
    final size = widget.size;
    final innerSize = size * (200 / 220);
    final iconSize = (size * 0.22).clamp(32.0, 48.0);
    final labelSize = widget.isActive
        ? (size * 0.127).clamp(20.0, 28.0)
        : (size * 0.1).clamp(16.0, 22.0);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: ringColor.withValues(alpha: widget.isActive ? 0.55 : 0.2),
                width: 3,
              ),
            ),
          ),
          if (widget.isActive)
            Container(
              width: innerSize,
              height: innerSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ringColor.withValues(alpha: 0.08),
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: Tween<double>(begin: 0.35, end: 1).animate(_iconPulse),
                child: Icon(
                  widget.broadcastActive
                      ? Icons.videocam_rounded
                      : widget.isRecording
                          ? Icons.videocam_rounded
                          : Icons.videocam_outlined,
                  size: iconSize,
                  color: iconColor,
                ),
              ),
              SizedBox(height: (size * 0.055).clamp(6.0, 12.0)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.11),
                child: Text(
                  widget.isActive
                      ? (widget.elapsedLabel ?? '00:00')
                      : 'CAPTURE',
                  style: TextStyle(
                    fontSize: labelSize,
                    fontWeight: FontWeight.w900,
                    letterSpacing: widget.isActive ? 1 : 2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.textPrimary,
                  ),
                ),
              ),
              SizedBox(height: (size * 0.027).clamp(4.0, 6.0)),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: size * 0.88),
                child: _BroadcastStatusChip(
                  statusText: widget.isActive
                      ? 'Recording…'
                      : widget.statusText,
                  isRecording: widget.isActive,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DockIcon extends StatelessWidget {
  const _DockIcon({
    required this.icon,
    required this.label,
    this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Column(
        children: [
          IconButton.filledTonal(
            onPressed: enabled ? onTap : null,
            icon: Icon(icon),
            style: IconButton.styleFrom(
              backgroundColor: palette.elevated,
              foregroundColor: palette.accent,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _BroadcastStatusChip extends StatefulWidget {
  const _BroadcastStatusChip({
    required this.statusText,
    required this.isRecording,
  });

  final String statusText;
  final bool isRecording;

  @override
  State<_BroadcastStatusChip> createState() => _BroadcastStatusChipState();
}

class _BroadcastStatusChipState extends State<_BroadcastStatusChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;
  late final Animation<double> _glowOpacity;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseScale = Tween<double>(begin: 1.0, end: 1.35).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _glowOpacity = Tween<double>(begin: 0.10, end: 0.22).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _BroadcastStatusChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    if (widget.isRecording || widget.statusText == 'Recording...') {
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Color dotColor = Colors.grey;

    if (widget.statusText == 'Broadcast paused') {
      dotColor = AppColors.primaryOrangeLight;
    } else if (widget.isRecording || widget.statusText == 'Recording...') {
      dotColor = Colors.green;
    } else if (widget.statusText ==
        'Select ${AppConfig.appDisplayName} in Broadcast Picker') {
      dotColor = AppColors.primaryOrange;
    }

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final isActive = widget.isRecording || widget.statusText == 'Recording...';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: dotColor.withValues(alpha: 0.5)),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: dotColor.withValues(alpha: _glowOpacity.value),
                      blurRadius: 10,
                      spreadRadius: 1.5,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                alignment: Alignment.center,
                child: ScaleTransition(
                  scale: _pulseScale,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _compactStatusLabel(widget.statusText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Prefer short chip copy so the ring label fits on SE-sized layouts.
  String _compactStatusLabel(String raw) {
    switch (raw) {
      case 'Ready to record':
        return 'Ready';
      case 'Use physical iPhone':
        return 'Use iPhone';
      case 'Confirm broadcast in Apple’s picker':
        return 'Confirm picker';
      case 'Select ${AppConfig.appDisplayName} in Broadcast Picker':
        return 'Select app';
      case 'Recording in-app only…':
        return 'Recording…';
      default:
        return raw;
    }
  }
}
