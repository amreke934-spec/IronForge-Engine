import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/l10n_helpers.dart';
import '../theme/forge_theme.dart';

enum DashboardTab {
  home(Icons.dashboard_rounded),
  history(Icons.history_rounded),
  settings(Icons.tune_rounded);

  const DashboardTab(this.icon);

  final IconData icon;
}

/// Floating rounded card bottom navigation bar with three concise tabs.
class FloatingBottomNav extends StatelessWidget {
  const FloatingBottomNav({
    super.key,
    required this.activeTab,
    required this.onTabSelected,
  });

  final DashboardTab activeTab;
  final ValueChanged<DashboardTab> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xF212161F),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ForgeColors.borderStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: DashboardTab.values.map((tab) {
          final isSelected = tab == activeTab;
          final label = tab.localizedLabel(l10n);

          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: label,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (!isSelected) {
                    HapticFeedback.selectionClick();
                    onTabSelected(tab);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  height: 52,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? ForgeColors.surfaceElevated
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? ForgeColors.borderStrong
                          : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        tab.icon,
                        size: 20,
                        color: isSelected
                            ? ForgeColors.accent
                            : ForgeColors.textMuted,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? ForgeColors.textPrimary
                              : ForgeColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
