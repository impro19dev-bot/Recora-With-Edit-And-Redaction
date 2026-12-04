import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../services/ad_service.dart';
import '../../services/photos_permission_service.dart';
import '../../services/video_library_service.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/premium_ui.dart';
import '../../widgets/vault_screen_header.dart';
import '../privacy/privacy_screen.dart';
import '../privacy/protect_clip_picker_screen.dart';
import 'video_annotate_studio_screen.dart';
import 'video_merge_studio_screen.dart';
import 'video_studio_screen.dart';
import 'video_zoom_studio_screen.dart';

/// Unified Video Studio hub — discoverability for all editing tools.
class StudioHubScreen extends StatefulWidget {
  const StudioHubScreen({
    super.key,
    this.onOpenClips,
  });

  final VoidCallback? onOpenClips;

  @override
  State<StudioHubScreen> createState() => StudioHubScreenState();
}

class StudioHubScreenState extends State<StudioHubScreen> {
  final _library = VideoLibraryService();
  List<AssetEntity> _videos = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // Do not probe Photos here — MainShell IndexedStack builds this tab
    // eagerly, and a library fetch can present the iOS limited-library
    // sheet over Record. MainShell calls reload() when Studio is selected.
  }

  Future<void> reload() async {
    setState(() => _loading = true);
    try {
      final granted = await PhotosPermissionService.isAccessGranted();
      if (!granted) {
        if (!mounted) return;
        setState(() {
          _videos = const [];
          _loading = false;
        });
        return;
      }
      final list = await _library.loadVideos(size: 40);
      if (!mounted) return;
      setState(() {
        _videos = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<AssetEntity?> _pickClip({required String purpose}) async {
    final granted = await PhotosPermissionService.requestAccess();
    if (!granted) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photos access is required.')),
      );
      return null;
    }
    await reload();
    if (!mounted) return null;
    if (_videos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No clips yet. Record one first, then $purpose.')),
      );
      widget.onOpenClips?.call();
      return null;
    }

    return showModalBottomSheet<AssetEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final palette = context.palette;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.55,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Choose a clip',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _videos.length,
                    itemBuilder: (context, index) {
                      final v = _videos[index];
                      return ListTile(
                        title: Text(v.title ?? 'Recording'),
                        subtitle: Text(_fmtDuration(v.duration)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, v),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _fmtDuration(int seconds) {
    final d = Duration(seconds: seconds < 0 ? 0 : seconds);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.inMinutes}:${two(d.inSeconds.remainder(60))}';
  }

  Future<void> _openTrim() async {
    await AdService.instance.rewarded('hub_trim_aspect');
    if (!mounted) return;
    final clip = await _pickClip(purpose: 'trim');
    if (clip == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => VideoStudioScreen(video: clip)),
    );
    await reload();
  }

  Future<void> _openAnnotate() async {
    await AdService.instance.rewarded('hub_text_annotations');
    if (!mounted) return;
    final clip = await _pickClip(purpose: 'annotate');
    if (clip == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoAnnotateStudioScreen(video: clip),
      ),
    );
    await reload();
  }

  Future<void> _openZoom() async {
    await AdService.instance.rewarded('hub_guided_zoom');
    if (!mounted) return;
    final clip = await _pickClip(purpose: 'zoom');
    if (clip == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoZoomStudioScreen(video: clip),
      ),
    );
    await reload();
  }

  Future<void> _openMerge() async {
    await AdService.instance.rewarded('hub_merge_clips');
    if (!mounted) return;
    final granted = await PhotosPermissionService.requestAccess();
    if (!granted || !mounted) return;
    await reload();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoMergeStudioScreen(libraryVideos: _videos),
      ),
    );
    await reload();
  }

  Future<void> _openPrivacy() async {
    await AdService.instance.rewarded('hub_privacy_shield');
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
    );
  }

  Future<void> _openPrivacyPicker() async {
    await AdService.instance.rewarded('hub_cover_a_clip');
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ProtectClipPickerScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      children: [
        const VaultScreenHeader(
          title: 'Studio',
          subtitle: 'Trim · Merge · Annotate · Zoom · Privacy',
        ),
        Expanded(
          child: RefreshIndicator(
            color: palette.accent,
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
              children: [
                PremiumCard(
                  accentBorder: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VIDEO STUDIO',
                        style: AppDesign.sectionLabel(palette.accent),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Professional editing for screen recordings',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _loading
                            ? 'Loading library…'
                            : '${_videos.length} clip${_videos.length == 1 ? '' : 's'} ready to edit',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text('EDIT', style: AppDesign.sectionLabel(palette.accent)),
                const SizedBox(height: 10),
                StudioToolTile(
                  icon: Icons.content_cut_rounded,
                  title: 'Trim & Aspect',
                  subtitle: 'Cut length · 9:16 / 16:9 / 1:1 social export',
                  onTap: _openTrim,
                ),
                const SizedBox(height: 10),
                StudioToolTile(
                  icon: Icons.merge_type_rounded,
                  title: 'Merge Clips',
                  subtitle: 'Combine and reorder multiple recordings',
                  onTap: _openMerge,
                ),
                const SizedBox(height: 10),
                StudioToolTile(
                  icon: Icons.text_fields_rounded,
                  title: 'Text & Annotations',
                  subtitle: 'Titles, arrows, shapes, timed overlays',
                  onTap: _openAnnotate,
                ),
                const SizedBox(height: 10),
                StudioToolTile(
                  icon: Icons.zoom_in_map_rounded,
                  title: 'Guided Zoom',
                  subtitle: 'Keyframe zoom for tutorials and demos',
                  onTap: _openZoom,
                ),
                const SizedBox(height: 18),
                Text(
                  'PRIVACY SHIELD',
                  style: AppDesign.sectionLabel(palette.accent),
                ),
                const SizedBox(height: 10),
                StudioToolTile(
                  icon: Icons.shield_rounded,
                  title: 'Privacy Shield',
                  subtitle: 'OCR scan · covers · safe export',
                  badge: 'Protect',
                  onTap: _openPrivacy,
                ),
                const SizedBox(height: 10),
                StudioToolTile(
                  icon: Icons.blur_on_rounded,
                  title: 'Cover a clip',
                  subtitle: 'Pick from Photos and hide sensitive info',
                  onTap: _openPrivacyPicker,
                ),
                const SizedBox(height: 18),
                if (widget.onOpenClips != null)
                  OutlinedButton.icon(
                    onPressed: widget.onOpenClips,
                    icon: const Icon(Icons.collections_bookmark_outlined),
                    label: const Text('Open Clips library'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
