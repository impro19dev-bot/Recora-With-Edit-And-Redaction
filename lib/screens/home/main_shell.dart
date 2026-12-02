import 'package:flutter/material.dart';

import '../../widgets/vault_bottom_nav.dart';
import '../privacy/privacy_screen.dart';
import '../record/record_screen.dart';
import '../settings/settings_screen.dart';
import '../studio/studio_hub_screen.dart';
import '../videos/videos_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  /// Recording-first: open on Record tab.
  AppTab _currentTab = AppTab.record;
  final GlobalKey<VideosScreenState> _videosKey = GlobalKey<VideosScreenState>();
  final GlobalKey<StudioHubScreenState> _studioKey =
      GlobalKey<StudioHubScreenState>();

  AppTab get currentTab => _currentTab;

  void selectTab(AppTab tab, {bool requestPhotosPermission = true}) =>
      _selectTab(tab, requestPhotosPermission: requestPhotosPermission);

  void _refreshAfterRecording() {
    _videosKey.currentState?.reloadVideos();
    _studioKey.currentState?.reload();
  }

  void _selectTab(
    AppTab tab, {
    bool requestPhotosPermission = true,
  }) {
    if (tab == _currentTab) return;
    setState(() => _currentTab = tab);
    if (tab == AppTab.clips) {
      _videosKey.currentState?.reloadVideos(
        requestPermission: requestPhotosPermission,
      );
    }
    if (tab == AppTab.studio) {
      _studioKey.currentState?.reload();
    }
  }

  Future<void> _openPrivacy() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentTab.index,
        children: [
          RecordScreen(
            onRecordingSaved: _refreshAfterRecording,
            onOpenLibrary: () => _selectTab(AppTab.clips),
            onOpenPrivacy: _openPrivacy,
            onOpenStudio: () => _selectTab(AppTab.studio),
            isTabActive: _currentTab == AppTab.record,
          ),
          StudioHubScreen(
            key: _studioKey,
            onOpenClips: () => _selectTab(AppTab.clips),
          ),
          VideosScreen(key: _videosKey),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: VaultBottomNav(
        currentTab: _currentTab,
        onTabSelected: _selectTab,
      ),
    );
  }
}
