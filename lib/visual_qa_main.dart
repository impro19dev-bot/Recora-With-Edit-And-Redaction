import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import 'config/app_config.dart';
import 'controllers/recording_status_controller.dart';
import 'controllers/theme_controller.dart';
import 'main.dart' show themeController;
import 'screens/home/main_shell.dart';
import 'screens/privacy/privacy_screen.dart';
import 'screens/studio/video_annotate_studio_screen.dart';
import 'screens/studio/video_merge_studio_screen.dart';
import 'screens/studio/video_studio_screen.dart';
import 'screens/studio/video_zoom_studio_screen.dart';
import 'services/photos_permission_service.dart';
import 'services/theme_preference_service.dart';
import 'services/video_library_service.dart';
import 'theme/app_theme.dart';
import 'widgets/global_recording_indicator.dart';
import 'widgets/vault_bottom_nav.dart';

/// Visual QA harness — holds each screen until host writes `CAPTURED` phase.
///
/// `flutter run -t lib/visual_qa_main.dart -d DEVICE_UDID`
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await themeController.load();
  await themeController.setPreference(AppThemePreference.dark);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const VisualQaApp());
}

final _qaShellKey = GlobalKey<MainShellState>();
final _qaPhase = ValueNotifier<String>('boot');

class VisualQaApp extends StatelessWidget {
  const VisualQaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: themeController,
      child: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return MaterialApp(
            title: '${AppConfig.appDisplayName} Visual QA',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            builder: (context, child) {
              return Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  GlobalRecordingIndicator(
                    controller: recordingStatusController,
                  ),
                  Positioned(
                    right: 8,
                    top: 48,
                    child: IgnorePointer(
                      child: ValueListenableBuilder<String>(
                        valueListenable: _qaPhase,
                        builder: (_, phase, _) => Material(
                          color: Colors.black54,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              'QA: $phase',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            home: const VisualQaHost(),
          );
        },
      ),
    );
  }
}

class VisualQaHost extends StatefulWidget {
  const VisualQaHost({super.key});

  @override
  State<VisualQaHost> createState() => _VisualQaHostState();
}

class _VisualQaHostState extends State<VisualQaHost> {
  Directory? _outDir;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      _outDir = Directory('${docs.path}/visual_qa');
      if (_outDir!.existsSync()) {
        _outDir!.deleteSync(recursive: true);
      }
      _outDir!.createSync(recursive: true);

      // Do not call requestPermissionExtend here — on Simulator it can
      // present a blocking limited-library sheet before STATUS is written.
      PhotosPermissionService.unlockLibraryBrowse();
      await PhotoManager.setIgnorePermissionCheck(true);
      await _appendLog('boot ignorePermissionCheck=true');

      await Future<void>.delayed(const Duration(milliseconds: 700));
      await _hold('01_record');

      _qaShellKey.currentState?.selectTab(
        AppTab.studio,
        requestPhotosPermission: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await _hold('02_studio');

      // Avoid Photos limited-library sheet during automated capture.
      _qaShellKey.currentState?.selectTab(
        AppTab.clips,
        requestPhotosPermission: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await _hold('03_clips');

      _qaShellKey.currentState?.selectTab(
        AppTab.settings,
        requestPhotosPermission: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await _hold('04_settings');

      _qaShellKey.currentState?.selectTab(
        AppTab.studio,
        requestPhotosPermission: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 350));

      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 550));
      await _hold('05_privacy_shield');
      if (mounted) Navigator.of(context).pop();
      await Future<void>.delayed(const Duration(milliseconds: 400));

      // Avoid PhotoKit limited-library sheets during capture: only open
      // editors when assets are already readable without a prompt.
      final videos = await _loadVideosQuiet();
      await _appendLog('editors videos=${videos.length}');
      if (videos.isNotEmpty) {
        final clip = videos.first;

        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoStudioScreen(video: clip),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 900));
        await _hold('06_trim_editor');
        if (mounted) Navigator.of(context).pop();
        await Future<void>.delayed(const Duration(milliseconds: 400));

        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoMergeStudioScreen(libraryVideos: videos),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await _hold('07_merge_editor');
        if (mounted) Navigator.of(context).pop();
        await Future<void>.delayed(const Duration(milliseconds: 400));

        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoAnnotateStudioScreen(video: clip),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 900));
        await _hold('08_annotate_editor');
        if (mounted) Navigator.of(context).pop();
        await Future<void>.delayed(const Duration(milliseconds: 400));

        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VideoZoomStudioScreen(video: clip),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 900));
        await _hold('09_zoom_editor');
        if (mounted) Navigator.of(context).pop();
      } else {
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  const VideoMergeStudioScreen(libraryVideos: []),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 600));
        await _hold('07_merge_editor_empty');
        if (mounted) Navigator.of(context).pop();
        await _writeMarker('NO_CLIPS');
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }

      await _writeMarker('DONE');
      _qaPhase.value = 'done';
    } catch (e, st) {
      await _writeMarker('ERROR:$e\n$st');
      _qaPhase.value = 'error';
    }
  }

  Future<List<AssetEntity>> _loadVideosQuiet() async {
    PhotosPermissionService.unlockLibraryBrowse();
    final permitted = await PhotosPermissionService.isAccessGranted();
    if (!permitted) {
      await _appendLog('albums=skipped (no photos access)');
      return const [];
    }
    try {
      final videos = await VideoLibraryService().loadVideos(size: 20);
      await _appendLog('videos=${videos.length}');
      return videos;
    } catch (e) {
      await _appendLog('loadVideos error: $e');
      return const [];
    }
  }

  /// Hold until host captures and writes `CAPTURED` for [name].
  Future<void> _hold(String name) async {
    if (!mounted || _outDir == null) return;
    _qaPhase.value = name;
    final captured = File('${_outDir!.path}/CAPTURED.txt');
    if (captured.existsSync()) {
      captured.deleteSync();
    }
    await _writeMarker('PHASE:$name');
    // Wait for host handshake (max ~12s).
    for (var i = 0; i < 60; i++) {
      if (captured.existsSync()) {
        final value = await captured.readAsString();
        if (value.trim() == name) {
          return;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await _appendLog('TIMEOUT waiting capture for $name');
  }

  Future<void> _writeMarker(String text) async {
    if (_outDir == null) return;
    await File('${_outDir!.path}/STATUS.txt').writeAsString(text);
  }

  Future<void> _appendLog(String line) async {
    if (_outDir == null) return;
    final file = File('${_outDir!.path}/LOG.txt');
    await file.writeAsString(
      '${DateTime.now().toIso8601String()} $line\n',
      mode: FileMode.append,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MainShell(key: _qaShellKey);
  }
}
