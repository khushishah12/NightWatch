import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_state_views.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';

enum SharedStatusMode {
  deviceOffline('Device Offline'),
  noInternet('No Internet'),
  monitoringUnavailable('Monitoring Unavailable'),
  loading('Loading'),
  empty('Empty'),
  error('Error');

  const SharedStatusMode(this.label);
  final String label;
}

/// Shared connectivity and state view faithful to Stitch `no_internet_device_offline/code.html`
/// while providing preview tabs for all Phase 2 shared UI states.
class ConnectivityStatusScreen extends StatefulWidget {
  const ConnectivityStatusScreen({super.key});

  @override
  State<ConnectivityStatusScreen> createState() =>
      _ConnectivityStatusScreenState();
}

class _ConnectivityStatusScreenState extends State<ConnectivityStatusScreen> {
  SharedStatusMode _mode = SharedStatusMode.deviceOffline;
  bool _calling = false;
  bool _rechecking = false;

  Future<void> _recheckConnection() async {
    setState(() {
      _rechecking = true;
      _calling = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    setState(() => _rechecking = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Connection check finished (demo state view).'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badgeLabel = switch (_mode) {
      SharedStatusMode.deviceOffline => 'Offline / Unknown',
      SharedStatusMode.noInternet => 'No Internet',
      SharedStatusMode.monitoringUnavailable => 'Unavailable',
      SharedStatusMode.loading => 'Checking',
      SharedStatusMode.empty => 'No Items',
      SharedStatusMode.error => 'Error',
    };

    final badgeTone = switch (_mode) {
      SharedStatusMode.monitoringUnavailable => NwBadgeTone.warning,
      SharedStatusMode.error => NwBadgeTone.critical,
      SharedStatusMode.loading => NwBadgeTone.primary,
      _ => NwBadgeTone.neutral,
    };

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
                        context.go('/settings');
                      }
                    },
                    trailing: NwStatusBadge(label: badgeLabel, tone: badgeTone),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.pageMargin,
                    ),
                    itemCount: SharedStatusMode.values.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final item = SharedStatusMode.values[index];
                      final selected = item == _mode;
                      return ChoiceChip(
                        label: Text(item.label),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _mode = item;
                            _calling = false;
                          });
                        },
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
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: _rechecking
                        ? const NwLoadingState(
                            title: 'Checking device connection',
                            subtitle:
                                'Looking for the latest availability heartbeat...',
                          )
                        : _buildModeBody(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeBody() {
    switch (_mode) {
      case SharedStatusMode.loading:
        return const NwLoadingState();
      case SharedStatusMode.empty:
        return NwEmptyState(
          title: 'Nothing to show here yet',
          subtitle:
              'When check-ins, family updates, or alerts appear, they will show up right here.',
          actionLabel: 'Back to Offline View',
          onAction: () => setState(() => _mode = SharedStatusMode.deviceOffline),
        );
      case SharedStatusMode.error:
        return NwErrorState(
          onRetry: _recheckConnection,
        );
      case SharedStatusMode.noInternet:
        return _buildOfflineCards(
          icon: AppIcons.cloudOff,
          headline: 'No internet connection on this phone.',
          body:
              'Please check your Wi-Fi or mobile data. NightWatch will refresh updates as soon as you are back online.',
          metaTitle1: 'Connection',
          metaValue1: 'Offline',
          metaTitle2: 'Last Synced',
          metaValue2: 'Today, 1:42 PM',
          note:
              'Emergency phone calls on your carrier still work normally without mobile data.',
        );
      case SharedStatusMode.monitoringUnavailable:
        return _buildOfflineCards(
          icon: AppIcons.sensorsOff,
          headline: 'Safety monitoring is currently unavailable.',
          body:
              'Required activity or notification permissions may be turned off, or the phone battery saver paused background checks.',
          metaTitle1: 'Monitoring',
          metaValue1: 'Unavailable',
          metaTitle2: 'Last Active',
          metaValue2: 'Today, 1:15 PM',
          note:
              'Review Privacy & Permissions in Settings to restore continuous safety monitoring.',
        );
      case SharedStatusMode.deviceOffline:
        return _buildOfflineCards(
          icon: AppIcons.wifiOff,
          headline:
              'NightWatch cannot currently receive updates from this device.',
          body:
              'Monitoring availability is currently unknown because the phone is offline or out of reach. Please contact Arthur directly if you are concerned.',
          metaTitle1: 'Loved One',
          metaValue1: 'Arthur Miller',
          metaTitle2: 'Last Successful Update',
          metaValue2: 'Today, 1:42 PM',
          note:
              'NightWatch never marks an offline device as safe. Status will refresh automatically when connectivity returns.',
        );
    }
  }

  Widget _buildOfflineCards({
    required IconData icon,
    required String headline,
    required String body,
    required String metaTitle1,
    required String metaValue1,
    required String metaTitle2,
    required String metaValue2,
    required String note,
  }) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 40, color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                body,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        NwCard(
          borderRadius: AppRadii.xl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metaTitle1,
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          metaValue1,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metaTitle2,
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          metaValue2,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),
              Text(
                note,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        NwButton(
          label: 'Call Arthur Directly',
          icon: AppIcons.call,
          onPressed: () => setState(() => _calling = true),
        ),
        const SizedBox(height: AppSpacing.sm),
        NwButton(
          label: 'Check Connection Again',
          icon: AppIcons.refresh,
          variant: NwButtonVariant.outlined,
          minHeight: 48,
          onPressed: _recheckConnection,
        ),
        if (_calling) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Text(
              'Dialing Arthur Miller...',
              textAlign: TextAlign.center,
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
