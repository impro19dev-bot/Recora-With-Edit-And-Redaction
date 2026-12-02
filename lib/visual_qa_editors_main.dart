import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'config/app_config.dart';
import 'controllers/theme_controller.dart';
import 'main.dart' show themeController;
import 'models/studio_media_ref.dart';
import 'screens/studio/video_annotate_studio_screen.dart';
import 'screens/studio/video_merge_studio_screen.dart';
import 'screens/studio/video_studio_screen.dart';
import 'screens/studio/video_zoom_studio_screen.dart';
import 'services/theme_preference_service.dart';
import 'theme/app_theme.dart';

/// Debug-only visual QA for clip-backed editors (local sample files).
///
/// Not used by production `main.dart`. Release builds must not target this file.
///
/// `flutter run -t lib/visual_qa_editors_main.dart -d DEVICE_UDID`
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  assert(
    !kReleaseMode,
    'visual_qa_editors_main must not run in release mode',
  );
  await themeController.load();
  await themeController.setPreference(AppThemePreference.dark);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const EditorsQaApp());
}

final _qaPhase = ValueNotifier<String>('boot');

class EditorsQaApp extends StatelessWidget {
  const EditorsQaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: themeController,
      child: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return MaterialApp(
            title: '${AppConfig.appDisplayName} Editors QA',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            builder: (context, child) {
              return Stack(
                children: [
                  child ?? const SizedBox.shrink(),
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
            home: const EditorsQaHost(),
          );
        },
      ),
    );
  }
}

class EditorsQaHost extends StatefulWidget {
  const EditorsQaHost({super.key});

  @override
  State<EditorsQaHost> createState() => _EditorsQaHostState();
}

class _EditorsQaHostState extends State<EditorsQaHost> {
  Directory? _outDir;
  Directory? _mediaDir;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      _outDir = Directory('${docs.path}/visual_qa_editors');
      _mediaDir = Directory('${docs.path}/qa_samples');
      if (_outDir!.existsSync()) {
        _outDir!.deleteSync(recursive: true);
      }
      _outDir!.createSync(recursive: true);
      _mediaDir!.createSync(recursive: true);

      await _writeMarker('WAITING_MEDIA');
      _qaPhase.value = 'waiting_media';
      // Host copies portrait/landscape mp4s into Documents/qa_samples.
      final ready = await _waitForMedia();
      if (!ready) {
        await _writeMarker('ERROR:media timeout');
        return;
      }

      final landscape = File('${_mediaDir!.path}/sample_landscape.mp4');
      var portrait = File('${_mediaDir!.path}/sample_portrait.mp4');
      // Ensure upright 9:16 pixels (host-side rotate samples are often wrong).
      portrait = await _ensureUprightPortrait(landscape, portrait);
      final landRef =
          await _probe(landscape, id: 'qa-land', title: 'Landscape Sample');
      final portRef =
          await _probe(portrait, id: 'qa-port', title: 'Portrait Sample');

      await _openHold(
        '10_trim_portrait',
        VideoStudioScreen.fromFile(
          file: portrait,
          title: portRef.title,
          id: portRef.id,
        ),
      );
      await _openHold(
        '11_trim_landscape',
        VideoStudioScreen.fromFile(
          file: landscape,
          title: landRef.title,
          id: '${landRef.id}-trim',
        ),
      );

      await _openHold(
        '12_merge_multi',
        VideoMergeStudioScreen.fromMedia(clips: [portRef, landRef]),
      );

      await _openHold(
        '13_annotate_portrait',
        VideoAnnotateStudioScreen.fromFile(
          file: portrait,
          title: portRef.title,
          id: '${portRef.id}-ann',
        ),
      );
      await _openHold(
        '14_annotate_landscape',
        VideoAnnotateStudioScreen.fromFile(
          file: landscape,
          title: landRef.title,
          id: '${landRef.id}-ann',
        ),
      );

      await _openHold(
        '15_zoom_portrait',
        VideoZoomStudioScreen.fromFile(
          file: portrait,
          title: portRef.title,
          id: '${portRef.id}-zoom',
        ),
      );
      await _openHold(
        '16_zoom_landscape',
        VideoZoomStudioScreen.fromFile(
          file: landscape,
          title: landRef.title,
          id: '${landRef.id}-zoom',
        ),
      );

      await _writeMarker('DONE');
      _qaPhase.value = 'done';
    } catch (e, st) {
      await _writeMarker('ERROR:$e\n$st');
      _qaPhase.value = 'error';
    }
  }

  Future<bool> _waitForMedia() async {
    for (var i = 0; i < 90; i++) {
      final land = File('${_mediaDir!.path}/sample_landscape.mp4');
      final port = File('${_mediaDir!.path}/sample_portrait.mp4');
      if (land.existsSync() &&
          port.existsSync() &&
          land.lengthSync() > 1000 &&
          port.lengthSync() > 1000) {
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    return false;
  }

  /// Letterbox landscape into 720x1280 so preview is upright portrait.
  Future<File> _ensureUprightPortrait(File landscape, File portraitOut) async {
    final baked = File('${_mediaDir!.path}/sample_portrait_upright.mp4');
    if (baked.existsSync() && baked.lengthSync() > 1000) {
      return baked;
    }
    final cmd =
        "-y -i \"${landscape.path}\" -vf \"scale=720:1280:force_original_aspect_ratio=decrease,pad=720:1280:(ow-iw)/2:(oh-ih)/2:black\" -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest \"${baked.path}\"";
    final session = await FFmpegKit.execute(cmd);
    final code = await session.getReturnCode();
    if (ReturnCode.isSuccess(code) && baked.existsSync()) {
      await _appendLog('portrait baked via ffmpeg');
      return baked;
    }
    await _appendLog('portrait ffmpeg failed; using host sample');
    return portraitOut;
  }

  Future<StudioMediaRef> _probe(File file, {required String id, required String title}) async {
    final controller = VideoPlayerController.file(file);
    try {
      await controller.initialize();
      final size = controller.value.size;
      final duration = controller.value.duration;
      return StudioMediaRef.fromFile(
        file: file,
        id: id,
        title: title,
        width: size.width.round().clamp(2, 7680),
        height: size.height.round().clamp(2, 7680),
        duration: duration,
      );
    } finally {
      await controller.dispose();
    }
  }

  Future<void> _openHold(String phase, Widget screen) async {
    if (!mounted) return;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => screen),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await _hold(phase);
    if (mounted) Navigator.of(context).pop();
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  Future<void> _hold(String name) async {
    if (!mounted || _outDir == null) return;
    _qaPhase.value = name;
    final captured = File('${_outDir!.path}/CAPTURED.txt');
    if (captured.existsSync()) captured.deleteSync();
    await _writeMarker('PHASE:$name');
    for (var i = 0; i < 120; i++) {
      if (captured.existsSync()) {
        final value = (await captured.readAsString()).trim();
        if (value == name) return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    await _appendLog('TIMEOUT waiting capture for $name');
  }

  Future<void> _writeMarker(String text) async {
    if (_outDir == null) return;
    await File('${_outDir!.path}/STATUS.txt').writeAsString(text);
  }

  Future<void> _appendLog(String line) async {
    if (_outDir == null) return;
    await File('${_outDir!.path}/LOG.txt').writeAsString(
      '${DateTime.now().toIso8601String()} $line\n',
      mode: FileMode.append,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF101114)
        : Colors.white;
    return Scaffold(
      backgroundColor: palette,
      body: Center(
        child: ValueListenableBuilder<String>(
          valueListenable: _qaPhase,
          builder: (_, phase, _) => Text(
            'Editors QA\n$phase',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ),
      ),
    );
  }
}
