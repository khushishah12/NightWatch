import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_state_views.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

enum _AlertFilter {
  all('All'),
  urgent('Urgent'),
  attention('Needs Attention'),
  resolved('Resolved');

  const _AlertFilter(this.label);
  final String label;
}

/// Alerts & Notifications screen matching Stitch `alerts_and_notifications/code.html`.
class AlertsAndNotificationsScreen extends ConsumerStatefulWidget {
  const AlertsAndNotificationsScreen({super.key});

  @override
  ConsumerState<AlertsAndNotificationsScreen> createState() =>
      _AlertsAndNotificationsScreenState();
}

class _AlertsAndNotificationsScreenState
    extends ConsumerState<AlertsAndNotificationsScreen> {
  _AlertFilter _filter = _AlertFilter.all;

  @override
  Widget build(BuildContext context) {
    final allAlerts = ref.watch(allSafetyAlertsProvider);
    final safetyState = ref.watch(safetyEngineProvider);
    final filteredAlerts = allAlerts.where((alert) {
      return switch (_filter) {
        _AlertFilter.all => true,
        _AlertFilter.urgent => alert.category == AlertCategory.urgent,
        _AlertFilter.attention => alert.category == AlertCategory.attention,
        _AlertFilter.resolved => alert.category == AlertCategory.resolved,
      };
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.xl,
        AppSpacing.pageMargin,
        AppSpacing.xl,
      ),
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Alerts & Notifications',
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Notification settings',
              onPressed: () =>
                  context.push(RoutePaths.caregiverNotificationSettings),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surfaceCard,
                foregroundColor: AppColors.onSurface,
                side: const BorderSide(color: AppColors.outlineVariant),
                minimumSize: const Size(40, 40),
              ),
              icon: const Icon(AppIcons.tune, size: 20),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Filter Chips
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _AlertFilter.values.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.xs),
            itemBuilder: (context, index) {
              final item = _AlertFilter.values[index];
              final selected = item == _filter;
              return ChoiceChip(
                label: Text(item.label),
                selected: selected,
                onSelected: (_) => setState(() => _filter = item),
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surfaceCard,
                labelStyle: AppTypography.labelSm.copyWith(
                  color: selected
                      ? AppColors.onPrimary
                      : AppColors.onSurfaceVariant,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.pillBorderRadius,
                  side: BorderSide(color: AppColors.outlineVariant),
                ),
                showCheckmark: false,
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        if (safetyState.queuedNotifications.isNotEmpty) ...[
          NwCard(
            backgroundColor: AppColors.primaryContainer.withValues(alpha: 0.45),
            borderColor: AppColors.primary.withValues(alpha: 0.3),
            child: Row(
              children: [
                const Icon(
                  AppIcons.notificationsFilled,
                  color: AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Local Caregiver Queue: ${safetyState.queuedNotifications.length} alert(s) ready for family review',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        if (filteredAlerts.isEmpty)
          NwEmptyState(
            title: 'No alerts in this category',
            subtitle:
                'Everything looks calm here. Select All to view previous activity.',
            icon: AppIcons.notificationsOutlined,
            actionLabel: 'Show All Alerts',
            onAction: () => setState(() => _filter = _AlertFilter.all),
          )
        else
          for (final alert in filteredAlerts) ...[
            _AlertListCard(
              alert: alert,
              onTap: () {
                ref.read(caregiverUiProvider.notifier).selectAlert(alert.id);
                context.push(RoutePaths.caregiverIncidentDetails);
              },
            ),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }
}

class _AlertListCard extends StatelessWidget {
  const _AlertListCard({required this.alert, required this.onTap});

  final SafetyAlertItem alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (tone, borderColor) = switch (alert.category) {
      AlertCategory.urgent => (
        NwBadgeTone.critical,
        AppColors.critical.withValues(alpha: 0.5),
      ),
      AlertCategory.attention => (
        alert.badgeLabel == 'Offline'
            ? NwBadgeTone.neutral
            : NwBadgeTone.warning,
        alert.badgeLabel == 'Offline'
            ? AppColors.outlineVariant
            : AppColors.warning.withValues(alpha: 0.5),
      ),
      AlertCategory.resolved => (
        NwBadgeTone.success,
        AppColors.outlineVariant,
      ),
    };

    return NwCard(
      onTap: onTap,
      borderRadius: AppRadii.xl,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              NwStatusBadge(
                label: alert.badgeLabel,
                tone: tone,
                showDot: false,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  alert.timestampLabel,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            alert.title,
            style: AppTypography.titleMd.copyWith(color: AppColors.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            '${alert.lovedOneName} • ${alert.summary}',
            style: AppTypography.bodySm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
