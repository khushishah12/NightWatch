import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';

/// Emergency SOS screen matching Stitch `emergency_sos/code.html`.
class EmergencySosScreen extends ConsumerStatefulWidget {
  const EmergencySosScreen({super.key});

  @override
  ConsumerState<EmergencySosScreen> createState() => _EmergencySosScreenState();
}

class _EmergencySosScreenState extends ConsumerState<EmergencySosScreen> {
  String? _statusMessage;

  Future<void> _confirmSosTrigger(String contactSummary) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Send Emergency Alert?',
      message:
          'This will immediately notify $contactSummary that you need assistance.',
      confirmLabel: 'Yes, Send Emergency Alert',
      cancelLabel: 'Cancel — Pressed by Mistake',
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    final event = await ref
        .read(safetyEngineProvider.notifier)
        .triggerEmergencySos();
    if (!mounted) return;
    setState(() {
      _statusMessage =
          'Emergency alert (${event.eventType.id}) saved locally and queued for $contactSummary.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(elderlyUiProvider).emergencyContacts;
    final l10n = ref.watch(l10nProvider);
    final summaryNames = contacts.isEmpty
        ? 'your emergency contacts'
        : contacts.take(2).map((c) => c.name).join(' and ');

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
                        context.go(RoutePaths.elderlyDashboard);
                      }
                    },
                    title: 'Emergency Help',
                    trailing: TextButton(
                      onPressed: () =>
                          context.push(RoutePaths.elderlyEmergencyContacts),
                      child: Text(
                        'Manage',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.secondaryAction,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      children: [
                        Text(
                          'Need help? Contact your family.',
                          textAlign: TextAlign.center,
                          style: AppTypography.headlineLg.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Press the SOS button to alert your emergency contacts right away.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyLg.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Large Red Circular SOS Button
                        Material(
                          color: AppColors.criticalAction,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: AppColors.criticalContainer,
                              width: 5,
                            ),
                          ),
                          elevation: 4,
                          child: InkWell(
                            onTap: () => _confirmSosTrigger(summaryNames),
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 176,
                              height: 176,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    AppIcons.emergency,
                                    size: 48,
                                    color: AppColors.onCriticalAction,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'SOS',
                                    style: AppTypography.headlineMd.copyWith(
                                      color: AppColors.onCriticalAction,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),

                        if (_statusMessage != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.md),
                            margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                            child: Text(
                              _statusMessage!,
                              textAlign: TextAlign.center,
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onPrimaryContainer,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],

                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Your Emergency Contacts',
                            style: AppTypography.titleLg.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        if (contacts.isEmpty) ...[
                          NwCard(
                            child: Column(
                              children: [
                                Text(
                                  'No family contacts added yet',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Add Indian family mobile contacts (+91) so SOS alerts notify someone right away.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                FilledButton.tonalIcon(
                                  onPressed: () => context.push(
                                    RoutePaths.elderlyEmergencyContacts,
                                  ),
                                  icon: const Icon(AppIcons.personAdd, size: 18),
                                  label: const Text('Add Family Contact'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        for (var i = 0; i < contacts.length; i++) ...[
                          if (i == 0)
                            NwCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 24,
                                        backgroundColor:
                                            AppColors.secondaryContainer,
                                        child: Text(
                                          contacts[i].initials,
                                          style: AppTypography.titleMd.copyWith(
                                            color:
                                                AppColors.onSecondaryContainer,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              contacts[i].name,
                                              style: AppTypography.titleMd
                                                  .copyWith(
                                                    color: AppColors.onSurface,
                                                  ),
                                            ),
                                            Text(
                                              '${contacts[i].relationship} • Primary Contact',
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.icon(
                                          onPressed: () {
                                            setState(() {
                                              _statusMessage =
                                                  'Calling ${contacts[i].name}...';
                                            });
                                          },
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 48),
                                            backgroundColor: AppColors.primary,
                                            foregroundColor:
                                                AppColors.onPrimary,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius:
                                                  AppRadii.buttonBorderRadius,
                                            ),
                                            textStyle: AppTypography.labelMd,
                                          ),
                                          icon: const Icon(
                                            AppIcons.call,
                                            size: 20,
                                          ),
                                          label: const Text('Call Contact'),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: FilledButton.icon(
                                          onPressed: () =>
                                              _confirmSosTrigger(summaryNames),
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 48),
                                            backgroundColor:
                                                AppColors.criticalContainer,
                                            foregroundColor:
                                                AppColors.onCriticalContainer,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius:
                                                  AppRadii.buttonBorderRadius,
                                            ),
                                            textStyle: AppTypography.labelMd,
                                          ),
                                          icon: const Icon(
                                            AppIcons.notificationImportant,
                                            size: 20,
                                          ),
                                          label: const Text('Send Alert'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            )
                          else
                            NwCard(
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppColors.primaryContainer,
                                    child: Text(
                                      contacts[i].initials,
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          contacts[i].name,
                                          style: AppTypography.titleMd.copyWith(
                                            color: AppColors.onSurface,
                                          ),
                                        ),
                                        Text(
                                          '${contacts[i].relationship} • Priority ${contacts[i].priority}',
                                          style: AppTypography.bodySm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  FilledButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _statusMessage =
                                            'Calling ${contacts[i].name}...';
                                      });
                                    },
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      backgroundColor:
                                          AppColors.surfaceContainer,
                                      foregroundColor: AppColors.onSurface,
                                      shape: const RoundedRectangleBorder(
                                        borderRadius:
                                            AppRadii.buttonBorderRadius,
                                      ),
                                      textStyle: AppTypography.labelMd,
                                    ),
                                    icon: const Icon(AppIcons.call, size: 18),
                                    label: const Text('Call'),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            l10n.indiaHelplinesTitle,
                            style: AppTypography.titleLg.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        NwCard(
                          child: Column(
                            children: [
                              for (final line in [
                                (
                                  number: AppConstants.indiaEmergencyNumber,
                                  label: 'National Emergency (Police / Fire / Ambulance)',
                                ),
                                (
                                  number: AppConstants.indiaAmbulanceNumber,
                                  label: 'Medical Emergency Ambulance (India)',
                                ),
                                (
                                  number: AppConstants.indiaElderLineNumber,
                                  label: 'Elder Line (Senior Citizen Helpline)',
                                ),
                              ]) ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            line.number,
                                            style: AppTypography.titleMd.copyWith(
                                              color: AppColors.criticalAction,
                                            ),
                                          ),
                                          Text(
                                            line.label,
                                            style: AppTypography.bodySm.copyWith(
                                              color: AppColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _statusMessage =
                                              'Dialing ${line.number} (${line.label})...';
                                        });
                                      },
                                      icon: const Icon(AppIcons.call, size: 16),
                                      label: const Text('Call'),
                                    ),
                                  ],
                                ),
                                if (line.number != AppConstants.indiaElderLineNumber)
                                  const Divider(height: 16),
                              ],
                            ],
                          ),
                        ),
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
