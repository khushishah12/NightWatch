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
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';
import 'package:nightwatch/services/winter_shield_service.dart';

/// Elderly-friendly NightWatch WinterShield hub covering Cold-Safety Monitor,
/// Weather & Fog Advisory, Winter Fall Prevention, Mobility, Wellness Check-in,
/// and Emergency Readiness Checklist.
class WinterShieldScreen extends ConsumerStatefulWidget {
  const WinterShieldScreen({super.key});

  @override
  ConsumerState<WinterShieldScreen> createState() => _WinterShieldScreenState();
}

class _WinterShieldScreenState extends ConsumerState<WinterShieldScreen> {
  final TextEditingController _tempController = TextEditingController();
  String? _feedbackMessage;

  @override
  void dispose() {
    _tempController.dispose();
    super.dispose();
  }

  NwBadgeTone _riskTone(WinterColdRiskLevel level) {
    return switch (level) {
      WinterColdRiskLevel.low => NwBadgeTone.success,
      WinterColdRiskLevel.moderate => NwBadgeTone.warning,
      WinterColdRiskLevel.high => NwBadgeTone.critical,
    };
  }

  Future<void> _saveManualTemp() async {
    final parsed = double.tryParse(_tempController.text.trim());
    if (parsed == null || parsed < -10 || parsed > 45) {
      setState(() {
        _feedbackMessage = 'Enter a valid room temperature between -10°C and 45°C.';
      });
      return;
    }
    await ref.read(winterShieldProvider.notifier).setManualIndoorTemp(parsed);
    if (!mounted) return;
    setState(() {
      _feedbackMessage =
          'Saved manual indoor reading (${parsed.toStringAsFixed(1)}°C).';
    });
  }

  @override
  Widget build(BuildContext context) {
    final winter = ref.watch(winterShieldProvider);
    final notifier = ref.read(winterShieldProvider.notifier);
    final l10n = ref.watch(l10nProvider);
    final risk = winter.assessment.riskLevel;
    final weather = winter.weather;
    final cold = winter.coldRecord;

    if (_tempController.text.isEmpty && cold.indoorTempCelsius != null) {
      _tempController.text = cold.indoorTempCelsius!.toStringAsFixed(1);
    }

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
                    AppSpacing.lg,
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
                    title: l10n.winterShieldTitle,
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: AppSpacing.pagePadding,
                    children: [
                      // Hero WinterShield Status Header
                      Container(
                        padding: AppSpacing.cardPaddingLarge,
                        decoration: BoxDecoration(
                          gradient: AppColors.winterHeaderGradient,
                          borderRadius: BorderRadius.circular(AppRadii.xl),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.shadowAmbient,
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(
                                  AppIcons.winterAc,
                                  color: AppColors.winterIceMuted,
                                  size: 24,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'NightWatch WinterShield',
                                    style: AppTypography.labelMd.copyWith(
                                      color: AppColors.winterFrostEnd,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label: risk.label,
                                  tone: _riskTone(risk),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Protecting Elderly People During Winter',
                              style: AppTypography.titleLg.copyWith(
                                color: AppColors.onPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              risk.summary,
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.winterFrostEnd,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // A. Winter Cold-Safety Monitor
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          gradient: AppColors.winterFrostGradient,
                          borderRadius: BorderRadius.circular(AppRadii.xl),
                          border: Border.all(
                            color: AppColors.winterFrostBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(
                                  AppIcons.thermostat,
                                  color: AppColors.winterNavy,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'Winter Cold-Safety Monitor',
                                    style: AppTypography.titleLg.copyWith(
                                      color: AppColors.onWinterFrost,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label: risk.label,
                                  tone: _riskTone(risk),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: _TempTile(
                                    label:
                                        weather.dataOrigin ==
                                            WeatherDataOrigin.liveApi
                                        ? 'Outdoor (Live GPS)'
                                        : 'Outdoor (Mock Weather)',
                                    value:
                                        '${weather.outdoorTempCelsius.toStringAsFixed(1)}°C',
                                    subtitle: weather.conditionLabel,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: _TempTile(
                                    label: 'Indoor Room',
                                    value: cold.indoorTempCelsius != null
                                        ? '${cold.indoorTempCelsius!.toStringAsFixed(1)}°C'
                                        : 'Not measured',
                                    subtitle: cold.indoorTempSource.label,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Note: Standard smartphones cannot measure ambient room temperature directly. Enter a thermometer reading below or connect a simulated external sensor.',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Material(
                              type: MaterialType.transparency,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'External Room Sensor Connected (Simulated BLE)',
                                  style: AppTypography.bodyMd.copyWith(
                                    color: AppColors.onSurface,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  cold.externalSensorEnabled
                                      ? 'Receiving simulated external sensor reading (19.5°C)'
                                      : 'No external thermometer paired; manual entry active',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                value: cold.externalSensorEnabled,
                                onChanged: (val) =>
                                    notifier.toggleExternalSensor(val),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _tempController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: 'Manual Indoor Temp (°C)',
                                      hintText: 'e.g. 18.0',
                                      filled: true,
                                      fillColor: AppColors.surfaceCard,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.md,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                FilledButton(
                                  onPressed: _saveManualTemp,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(88, 52),
                                  ),
                                  child: const Text('Save'),
                                ),
                              ],
                            ),
                            if (_feedbackMessage != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                _feedbackMessage!,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.secondaryAction,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              l10n.winterWarmQuestion,
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                for (final feeling in ThermalComfortFeeling.values)
                                  ChoiceChip(
                                    label: Text(feeling.label),
                                    selected: cold.thermalFeeling == feeling,
                                    onSelected: (_) =>
                                        notifier.setThermalComfort(feeling),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Warmth & Comfort Recommendations',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            for (final rec in winter.assessment.recommendations)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      AppIcons.winterCheckroom,
                                      size: 16,
                                      color: AppColors.winterIce,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        rec,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // E. Fog and Weather Safety
                      NwCard(
                        borderRadius: AppRadii.xl,
                        borderColor: weather.isHazardousOutdoor
                            ? AppColors.warning.withValues(alpha: 0.6)
                            : AppColors.outlineVariant,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(
                                  AppIcons.weatherFog,
                                  color: AppColors.winterNavy,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'Fog & Weather Safety',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label: weather.fogLevel,
                                  tone: weather.isHazardousOutdoor
                                      ? NwBadgeTone.warning
                                      : NwBadgeTone.success,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${weather.dataOrigin.label} • Visibility ~${weather.visibilityMeters} m',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.winterIce,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              weather.advisoryHeadline,
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              weather.advisoryDetail,
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: winter.isFetchingLiveWeather
                                    ? null
                                    : () => notifier
                                        .fetchLiveWeatherWithLocation(),
                                icon: const Icon(AppIcons.location, size: 18),
                                label: Text(
                                  winter.isFetchingLiveWeather
                                      ? 'Updating Live Weather...'
                                      : 'Update Live Weather via Location',
                                ),
                              ),
                            ),
                            if (winter.liveWeatherMessage != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                winter.liveWeatherMessage!,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.winterNavy,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Test Weather Scenario (Mock Placeholder):',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                for (final scenario
                                    in WinterShieldService.mockWeatherScenarios())
                                  ChoiceChip(
                                    label: Text(
                                      '${scenario.outdoorTempCelsius.toStringAsFixed(0)}°C ${scenario.fogLevel}',
                                    ),
                                    selected:
                                        scenario.scenarioId ==
                                        weather.scenarioId,
                                    onSelected: (_) => notifier
                                        .setWeatherScenario(scenario.scenarioId),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // D. Winter Wellness Check-in & B. Activity Shortcuts
                      NwCard(
                        borderRadius: AppRadii.xl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.winterCheckInAction,
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              winter.latestCheckIn == null
                                  ? 'Answer 5 quick questions about warmth, warm drinks, meals, and help.'
                                  : 'Latest: ${winter.latestCheckIn!.summaryLabel}',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              winter.assessment.inactivitySummary,
                              style: AppTypography.bodySm.copyWith(
                                color: winter
                                        .assessment
                                        .prolongedInactivityDetected
                                    ? AppColors.onWarningContainer
                                    : AppColors.onSurfaceVariant,
                                fontWeight: winter
                                        .assessment
                                        .prolongedInactivityDetected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            NwButton(
                              label: 'Start Winter Wellness Check-in',
                              variant: NwButtonVariant.successAction,
                              icon: AppIcons.warmDrink,
                              minHeight: AppSizing.elderlyActionMinHeight,
                              onPressed: () =>
                                  context.push(RoutePaths.elderlyWinterCheckIn),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'View Movement & Routine',
                              variant: NwButtonVariant.outlined,
                              icon: AppIcons.directionsWalk,
                              onPressed: () =>
                                  context.go(RoutePaths.elderlyActivity),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // C. Winter Fall Prevention Checklist + Existing Fall/SOS shortcuts
                      NwCard(
                        borderRadius: AppRadii.xl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Winter Fall Prevention',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label:
                                      '${winter.fallChecklistCompletedCount}/${winter.fallChecklist.length}',
                                  tone: NwBadgeTone.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Uses your existing NightWatch motion monitoring plus winter floor and fog precautions.',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Material(
                              type: MaterialType.transparency,
                              child: Column(
                                children: [
                                  for (final item in winter.fallChecklist)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: item.completed,
                                      title: Text(
                                        item.title,
                                        style: AppTypography.bodyMd.copyWith(
                                          color: AppColors.onSurface,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      subtitle: Text(
                                        item.description,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                      onChanged: (_) =>
                                          notifier.toggleChecklistItem(item.id),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => context.push(
                                      RoutePaths.elderlyMonitoringStatus,
                                    ),
                                    icon: const Icon(AppIcons.sensors, size: 18),
                                    label: const Text('Fall Monitor'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.criticalAction,
                                      foregroundColor:
                                          AppColors.onCriticalAction,
                                    ),
                                    onPressed: () =>
                                        context.push(RoutePaths.elderlySos),
                                    icon: const Icon(
                                      AppIcons.emergency,
                                      size: 18,
                                    ),
                                    label: const Text('Emergency SOS'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // F. Winter Emergency Readiness Checklist
                      NwCard(
                        borderRadius: AppRadii.xl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Winter Emergency Readiness',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label: '${winter.readinessPercentage}% Ready',
                                  tone: winter.readinessPercentage >= 80
                                      ? NwBadgeTone.success
                                      : NwBadgeTone.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            LinearProgressIndicator(
                              value: winter.readinessPercentage / 100.0,
                              minHeight: 8,
                              borderRadius: AppRadii.pillBorderRadius,
                              backgroundColor: AppColors.surfaceContainer,
                              color: winter.readinessPercentage >= 80
                                  ? AppColors.success
                                  : AppColors.winterIce,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Material(
                              type: MaterialType.transparency,
                              child: Column(
                                children: [
                                  for (final item in winter.readinessChecklist)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: item.completed,
                                      title: Text(
                                        item.title,
                                        style: AppTypography.bodyMd.copyWith(
                                          color: AppColors.onSurface,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      subtitle: Text(
                                        item.description,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                      onChanged: (_) =>
                                          notifier.toggleChecklistItem(item.id),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _TempTile extends StatelessWidget {
  const _TempTile({
    required this.label,
    required this.value,
    required this.subtitle,
  });

  final String label;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.winterFrostBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.headlineMd.copyWith(
              color: AppColors.winterNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
