import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../controllers/theme_controller.dart';
import '../../services/theme_preference_service.dart';
import '../../config/app_config.dart';
import '../../services/photos_permission_service.dart';
import '../../models/privacy_video_state.dart';
import '../../services/privacy_storage_service.dart';
import '../../services/video_library_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/privacy_status_badge.dart';
import '../../widgets/vault_screen_header.dart';
import '../privacy/privacy_studio_screen.dart';
import '../privacy/protect_clip_picker_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onGoToCapture,
    required this.onGoToLibrary,
    required this.onGoToProtect,
  });

  final VoidCallback onGoToCapture;
  final VoidCallback onGoToLibrary;
  final VoidCallback onGoToProtect;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final _storage = PrivacyStorageService.instance;
  final _library = VideoLibraryService();
  int _clipCount = 0;
  int _needsReview = 0;
  int _protected = 0;
  List<AssetEntity> _needsReviewClips = const [];
  Map<String, PrivacyVideoState> _states = {};
  bool _loading = false;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() => _loading = true);
    try {
      final granted = await PhotosPermissionService.requestAccess();
      if (!granted) {
        if (mounted) {
          setState(() {
            _permissionDenied = true;
            _clipCount = 0;
            _needsReview = 0;
            _protected = 0;
            _needsReviewClips = const [];
            _states = {};
            _loading = false;
          });
        }
        return;
      }

      final assets = await _library.loadVideos(size: 40);
      final states = await _storage.loadMany(assets.map((a) => a.id));
      if (!mounted) return;

      final reviewClips = <AssetEntity>[];
      var needsReview = 0;
      var protected = 0;
      for (final asset in assets) {
        final state = states[asset.id] ?? PrivacyVideoState.unreviewed(asset.id);
        if (state.needsReview) {
          needsReview++;
          if (reviewClips.length < 8) reviewClips.add(asset);
        }
        if (state.status == PrivacyClipStatus.protected ||
            state.status == PrivacyClipStatus.safeToShare) {
          protected++;
        }
      }

      setState(() {
        _permissionDenied = false;
        _clipCount = assets.length;
        _states = states;
        _needsReviewClips = reviewClips;
        _needsReview = needsReview;
        _protected = protected;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openStudio(AssetEntity video) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => PrivacyStudioScreen(video: video),
          ),
        )
        .then((_) => reload());
  }

  void _openProtectPicker() {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const ProtectClipPickerScreen(),
          ),
        )
        .then((_) => reload());
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.of(context);

    return RefreshIndicator(
      onRefresh: reload,
      color: palette.accent,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: VaultScreenHeader(
              title: AppConfig.appName,
              subtitle: AppConfig.appTagline,
              trailing: [
                ListenableBuilder(
                  listenable: themeController,
                  builder: (context, _) {
                    final dark =
                        Theme.of(context).brightness == Brightness.dark;
                    return VaultIconAction(
                      icon: dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      tooltip: dark ? 'Light mode' : 'Dark mode',
                      onPressed: () => themeController.setPreference(
                        dark
                            ? AppThemePreference.light
                            : AppThemePreference.dark,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _StatusBanner(
                needsReview: _needsReview,
                loading: _loading,
                onReview: widget.onGoToProtect,
                onImport: _openProtectPicker,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  _ActionRow(
                    title: 'Start Recording',
                    subtitle: 'Full-device capture with quality presets',
                    icon: Icons.fiber_manual_record,
                    onTap: widget.onGoToCapture,
                    primary: true,
                  ),
                  const SizedBox(height: 10),
                  _ActionRow(
                    title: 'Open Clips',
                    subtitle: 'Play, Edit in Studio, or Cover info',
                    icon: Icons.collections_bookmark_outlined,
                    onTap: widget.onGoToLibrary,
                  ),
                  const SizedBox(height: 10),
                  _ActionRow(
                    title: 'Privacy review',
                    subtitle: 'Optional — cover sensitive details before sharing',
                    icon: Icons.security_rounded,
                    onTap: widget.onGoToProtect,
                  ),
                  const SizedBox(height: 10),
                  _ActionRow(
                    title: 'Choose from Photos',
                    subtitle: 'Import a clip into privacy tools',
                    icon: Icons.photo_library_outlined,
                    onTap: _openProtectPicker,
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _MetricChips(
                loading: _loading,
                clips: _clipCount,
                review: _needsReview,
                protected: _protected,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 16,
                    decoration: BoxDecoration(
                      color: palette.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Queue to review',
                    style: AppDesign.sectionLabel(palette.textPrimary),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onGoToLibrary,
                    child: const Text('All clips'),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_permissionDenied)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Text(
                      'Photos access is needed to review and protect your clips.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: PhotoManager.openSetting,
                      child: const Text('Open Settings'),
                    ),
                  ],
                ),
              ),
            )
          else if (_needsReviewClips.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: AppDesign.accentBarCard(
                    background: palette.card,
                    accent: palette.accent,
                    border: palette.divider,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 36,
                        color: palette.accent,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _clipCount == 0
                            ? 'Nothing in the queue yet.\nChoose a clip from Photos or create a new one.'
                            : 'Recent clips look reviewed.\nChoose another clip anytime.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.textSecondary, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openProtectPicker,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Choose a clip'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final clip = _needsReviewClips[index];
                    final state = _states[clip.id] ??
                        PrivacyVideoState.unreviewed(clip.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _QueueItem(
                        index: index + 1,
                        title: clip.title ?? 'Clip',
                        duration: _formatDuration(clip.duration),
                        state: state,
                        onProtect: () => _openStudio(clip),
                      ),
                    );
                  },
                  childCount: _needsReviewClips.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.needsReview,
    required this.loading,
    required this.onReview,
    required this.onImport,
  });

  final int needsReview;
  final bool loading;
  final VoidCallback onReview;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final headline = loading
        ? 'Checking your clips…'
        : needsReview > 0
            ? '$needsReview clip${needsReview == 1 ? '' : 's'} waiting for review'
            : 'Ready to record — privacy tools stay optional';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppDesign.accentBarCard(
        background: palette.card,
        accent: palette.accent,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 72,
            decoration: BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRO RECORDER',
                  style: AppDesign.sectionLabel(palette.accent),
                ),
                const SizedBox(height: 6),
                Text(
                  headline,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Record your iPhone screen with real quality presets, then optionally review privacy before sharing.',
                  style: TextStyle(
                    color: palette.textSecondary,
                    height: 1.4,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: onReview,
                        child: const Text('Privacy'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onImport,
                        child: const Text('Import'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: primary ? palette.accent : palette.card,
      borderRadius: BorderRadius.circular(AppDesign.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: primary
              ? null
              : BoxDecoration(
                  border: Border.all(color: palette.divider),
                  borderRadius: BorderRadius.circular(AppDesign.radiusMd),
                ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: primary
                      ? Colors.white.withValues(alpha: 0.2)
                      : palette.accentSoft,
                  borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                ),
                child: Icon(
                  icon,
                  color: primary ? Colors.white : palette.accent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: primary ? Colors.white : palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: primary
                            ? Colors.white.withValues(alpha: 0.88)
                            : palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: primary
                    ? Colors.white.withValues(alpha: 0.85)
                    : palette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricChips extends StatelessWidget {
  const _MetricChips({
    required this.loading,
    required this.clips,
    required this.review,
    required this.protected,
  });

  final bool loading;
  final int clips;
  final int review;
  final int protected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _Chip(
          label: 'To review',
          value: loading ? '—' : '$review',
          palette: palette,
          emphasize: true,
        ),
        _Chip(
          label: 'Protected',
          value: loading ? '—' : '$protected',
          palette: palette,
        ),
        _Chip(
          label: 'Clips',
          value: loading ? '—' : '$clips',
          palette: palette,
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.value,
    required this.palette,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final AppPalette palette;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: emphasize ? palette.accent : palette.elevated,
        borderRadius: BorderRadius.circular(AppDesign.radiusXl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: emphasize ? Colors.white : palette.textPrimary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: emphasize
                  ? Colors.white.withValues(alpha: 0.9)
                  : palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueItem extends StatelessWidget {
  const _QueueItem({
    required this.index,
    required this.title,
    required this.duration,
    required this.state,
    required this.onProtect,
  });

  final int index;
  final String title;
  final String duration;
  final PrivacyVideoState state;
  final VoidCallback onProtect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(AppDesign.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onProtect,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: palette.divider),
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: palette.accent,
                child: Text(
                  '$index',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          duration,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        PrivacyStatusBadge(state: state, compact: true),
                      ],
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: onProtect,
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Cover'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
