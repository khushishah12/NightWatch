import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Family Notification Preferences screen matching Stitch
/// `family_notifications_settings/code.html`.
class FamilyNotificationSettingsScreen extends ConsumerStatefulWidget {
  const FamilyNotificationSettingsScreen({super.key});

  @override
  ConsumerState<FamilyNotificationSettingsScreen> createState() =>
      _FamilyNotificationSettingsScreenState();
}

class _FamilyNotificationSettingsScreenState
    extends ConsumerState<FamilyNotificationSettingsScreen> {
  late String _selectedLovedOneId;
  late bool _urgentAlerts;
  late bool _unansweredCheckIns;
  late bool _deviceOffline;
  late bool _dailySummary;
  late bool _quietHours;
  late String _sound;
  bool _saved = false;

  static const List<String> _sounds = [
    'Calm Chime (Default)',
    'Soft Bell',
    'Vibrate Only',
  ];

  @override
  void initState() {
    super.initState();
    final ui = ref.read(caregiverUiProvider);
    _selectedLovedOneId = ui.selectedLovedOneId;
    _urgentAlerts = ui.urgentAlertsEnabled;
    _unansweredCheckIns = ui.unansweredCheckInsEnabled;
    _deviceOffline = ui.deviceOfflineEnabled;
    _dailySummary = ui.dailySummaryEnabled;
    _quietHours = ui.quietHoursEnabled;
    _sound = _sounds.contains(ui.notificationSound)
        ? ui.notificationSound
        : _sounds.first;
  }

  void _savePreferences() {
    ref.read(caregiverUiProvider.notifier).updateNotificationPreferences(
      urgentAlerts: _urgentAlerts,
      unansweredCheckIns: _unansweredCheckIns,
      deviceOffline: _deviceOffline,
      dailySummary: _dailySummary,
      quietHours: _quietHours,
      sound: _sound,
    );
    setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    final caregiverState = ref.watch(caregiverUiProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizing.maxPhoneContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.xl,
                    AppSpacing.pageMargin,
                    AppSpacing.sm,
                  ),
                  child: NwTopBar(
                    onBack: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(RoutePaths.caregiverSettings);
                      }
                    },
                    title: 'Alert Settings',
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preferences for',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedLovedOneId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            fillColor: AppColors.surfaceCard,
                          ),
                          items: caregiverState.lovedOnes
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text('${p.name} (${p.relationship})'),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() {
                                _selectedLovedOneId = value;
                                _saved = false;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Alert Types
                        NwCard(
                          padding: EdgeInsets.zero,
                          borderRadius: AppRadii.xl,
                          child: Column(
                            children: [
                              _AlertToggleRow(
                                title: 'Urgent Alerts & SOS',
                                subtitle:
                                    'Immediate sound and high-priority banner',
                                value: _urgentAlerts,
                                onChanged: (v) => setState(() {
                                  _urgentAlerts = v;
                                  _saved = false;
                                }),
                              ),
                              const Divider(),
                              _AlertToggleRow(
                                title: 'Unanswered Check-ins',
                                subtitle: 'Notify if a prompt goes unanswered',
                                value: _unansweredCheckIns,
                                onChanged: (v) => setState(() {
                                  _unansweredCheckIns = v;
                                  _saved = false;
                                }),
                              ),
                              const Divider(),
                              _AlertToggleRow(
                                title: 'Device Offline',
                                subtitle:
                                    'Notify if unreachable for over 30 mins',
                                value: _deviceOffline,
                                onChanged: (v) => setState(() {
                                  _deviceOffline = v;
                                  _saved = false;
                                }),
                              ),
                              const Divider(),
                              _AlertToggleRow(
                                title: 'Daily Summary',
                                subtitle:
                                    'Evening recap of check-ins at 9:00 PM',
                                value: _dailySummary,
                                onChanged: (v) => setState(() {
                                  _dailySummary = v;
                                  _saved = false;
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Quiet Hours & Sound
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Quiet Hours',
                                          style: AppTypography.titleMd.copyWith(
                                            color: AppColors.onSurface,
                                          ),
                                        ),
                                        Text(
                                          'Urgent SOS alerts still break through',
                                          style: AppTypography.bodySm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Checkbox(
                                    value: _quietHours,
                                    onChanged: (v) => setState(() {
                                      _quietHours = v ?? true;
                                      _saved = false;
                                    }),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: _QuietHourBox(
                                      label: 'From',
                                      value: caregiverState.quietHoursStart,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: _QuietHourBox(
                                      label: 'Until',
                                      value: caregiverState.quietHoursEnd,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Notification Sound',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              DropdownButtonFormField<String>(
                                initialValue: _sound,
                                isExpanded: true,
                                items: _sounds
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() {
                                      _sound = value;
                                      _saved = false;
                                    });
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        NwButton(
                          label: 'Save Preferences',
                          onPressed: _savePreferences,
                        ),
                        if (_saved) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: AppColors.successContainer,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                            child: Text(
                              'Notification preferences saved.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSuccessContainer,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertToggleRow extends StatelessWidget {
  const _AlertToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.titleMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuietHourBox extends StatelessWidget {
  const _QuietHourBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.inputBorderRadius,
            border: Border.all(color: AppColors.outline),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                value,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const Icon(
                AppIcons.schedule,
                size: 16,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
