import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../services/recording_preference_service.dart';
import '../../services/replaykit_service.dart';
import '../../theme/app_design.dart';
import '../../theme/context_extensions.dart';
import '../../widgets/appearance_sheet.dart';
import '../../widgets/recording_help_dialog.dart';
import '../../widgets/vault_screen_header.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ReplayKitService _replayKit = ReplayKitService();
  bool _isSimulator = false;
  int _countdownSeconds = 3;
  bool _privacyPrompt = true;

  @override
  void initState() {
    super.initState();
    _loadSimulatorFlag();
    _loadRecordingPrefs();
  }

  Future<void> _loadSimulatorFlag() async {
    if (!Platform.isIOS) return;
    final isSimulator = await _replayKit.isSimulator();
    if (mounted) setState(() => _isSimulator = isSimulator);
  }

  Future<void> _loadRecordingPrefs() async {
    final countdown = await RecordingPreferenceService.loadCountdownSeconds();
    final privacy =
        await RecordingPreferenceService.loadPostRecordPrivacyPrompt();
    if (!mounted) return;
    setState(() {
      _countdownSeconds = countdown;
      _privacyPrompt = privacy;
    });
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await canLaunchUrl(uri)) {
      if (!mounted) return;
      _showMessage('Could not open link.');
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showPrivacyPolicy() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(
            '${AppConfig.appDisplayName} is a professional screen recorder for iPhone with optional '
            'editing and privacy tools. Recordings stay on your device unless you share them.\n\n'
            'Privacy review can scan for emails and phone numbers on-device and help you '
            'cover sensitive regions before sharing. No account is required and video '
            'content is not uploaded to our servers.\n\n'
            'Photos access is used to save and manage clips. Microphone access is optional '
            'when you capture with audio.\n\n'
            'Read the full privacy policy on our website.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _openUrl(AppConfig.privacyPolicyUrl);
            },
            child: const Text('Open website'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCountdown() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Off'),
                trailing: _countdownSeconds == 0
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, 0),
              ),
              ListTile(
                title: const Text('3 seconds'),
                trailing: _countdownSeconds == 3
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, 3),
              ),
              ListTile(
                title: const Text('5 seconds'),
                trailing: _countdownSeconds == 5
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, 5),
              ),
            ],
          ),
        );
      },
    );
    if (selected == null) return;
    await RecordingPreferenceService.saveCountdownSeconds(selected);
    if (mounted) setState(() => _countdownSeconds = selected);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final countdownLabel = switch (_countdownSeconds) {
      0 => 'Off',
      3 => '3 seconds',
      5 => '5 seconds',
      _ => '$_countdownSeconds seconds',
    };

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const VaultScreenHeader(
          title: 'Settings',
          subtitle: 'Preferences · privacy policy · support',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: AppDesign.accentBarCard(
              background: palette.card,
              accent: palette.accent,
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(AppDesign.radiusSm),
                  ),
                  child: const Icon(
                    Icons.videocam_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConfig.appDisplayName,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v${AppConfig.appVersion} · Pro recorder · iPhone',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _MenuTile(
          icon: Icons.timer_outlined,
          title: 'Recording countdown',
          subtitle: countdownLabel,
          onTap: _pickCountdown,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Material(
            color: palette.card,
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
            child: SwitchListTile.adaptive(
              value: _privacyPrompt,
              activeThumbColor: palette.accent,
              title: Text(
                'Post-recording privacy prompt',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              subtitle: Text(
                'Optional review after save — never blocks your clips',
                style: TextStyle(color: palette.textSecondary),
              ),
              onChanged: (value) async {
                setState(() => _privacyPrompt = value);
                await RecordingPreferenceService.savePostRecordPrivacyPrompt(
                  value,
                );
              },
            ),
          ),
        ),
        _MenuTile(
          icon: Icons.dark_mode_outlined,
          title: 'Appearance',
          subtitle: 'Light or dark theme',
          onTap: () => showAppearanceSheet(context),
        ),
        _MenuTile(
          icon: Icons.help_outline_rounded,
          title: 'Recording guide',
          onTap: () =>
              showRecordingHelpDialog(context, isSimulator: _isSimulator),
        ),
        _MenuTile(
          icon: Icons.privacy_tip_outlined,
          title: 'Privacy policy',
          onTap: _showPrivacyPolicy,
        ),
        if (AppConfig.showRateApp)
          _MenuTile(
            icon: Icons.star_outline_rounded,
            title: 'Rate on the App Store',
            onTap: () => _openUrl(AppConfig.appStoreReviewUrl!),
          ),
        _MenuTile(
          icon: Icons.mail_outline_rounded,
          title: 'Contact support',
          subtitle: AppConfig.supportEmail,
          onTap: () => _openUrl(AppConfig.supportEmailUrl),
        ),
        _MenuTile(
          icon: Icons.language_outlined,
          title: 'Help center',
          onTap: () => _openUrl(AppConfig.supportUrl),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Text(
            'Professional Screen Recorder with Smart Video Editing and Privacy Protection. Built for iPhone.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Material(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppDesign.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(AppDesign.radiusSm),
            ),
            child: Icon(icon, color: palette.accent, size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          subtitle: subtitle != null
              ? Text(subtitle!, style: TextStyle(color: palette.textSecondary))
              : null,
          trailing: Icon(Icons.chevron_right, color: palette.textSecondary),
        ),
      ),
    );
  }
}
