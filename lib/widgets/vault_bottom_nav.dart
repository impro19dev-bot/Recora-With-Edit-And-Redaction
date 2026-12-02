import 'package:flutter/material.dart';

import '../theme/app_design.dart';
import '../theme/context_extensions.dart';

enum AppTab { record, studio, clips, settings }

/// Four-tab premium navigation — Record is primary.
class VaultBottomNav extends StatelessWidget {
  const VaultBottomNav({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: palette.bottomNavBackground,
        border: Border(
          top: BorderSide(color: palette.divider),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 8, top: 8),
      child: SizedBox(
        height: AppDesign.bottomNavHeight - 10,
        child: Row(
          children: [
            _Slot(
              icon: Icons.fiber_manual_record_outlined,
              activeIcon: Icons.fiber_manual_record,
              label: 'Record',
              active: currentTab == AppTab.record,
              onTap: () => onTabSelected(AppTab.record),
            ),
            _Slot(
              icon: Icons.auto_fix_high_outlined,
              activeIcon: Icons.auto_fix_high,
              label: 'Studio',
              active: currentTab == AppTab.studio,
              onTap: () => onTabSelected(AppTab.studio),
            ),
            _Slot(
              icon: Icons.collections_bookmark_outlined,
              activeIcon: Icons.collections_bookmark_rounded,
              label: 'Clips',
              active: currentTab == AppTab.clips,
              onTap: () => onTabSelected(AppTab.clips),
            ),
            _Slot(
              icon: Icons.settings_outlined,
              activeIcon: Icons.settings_rounded,
              label: 'Settings',
              active: currentTab == AppTab.settings,
              onTap: () => onTabSelected(AppTab.settings),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Material(
          color: active ? palette.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDesign.radiusXl),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppDesign.radiusXl),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    active ? activeIcon : icon,
                    size: 22,
                    color: active ? Colors.white : palette.textSecondary,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? Colors.white : palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
