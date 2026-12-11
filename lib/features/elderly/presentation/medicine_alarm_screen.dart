import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/services/device_action_service.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';

/// Full-screen ringing medicine / routine alarm covering the entire elderly screen
/// with clear Snooze (10 min) and Dismiss controls (Requirement 4).
class MedicineAlarmScreen extends ConsumerStatefulWidget {
  const MedicineAlarmScreen({super.key, this.reminderOverride});

  final ReminderModel? reminderOverride;

  @override
  ConsumerState<MedicineAlarmScreen> createState() =>
      _MedicineAlarmScreenState();
}

class _MedicineAlarmScreenState extends ConsumerState<MedicineAlarmScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final DeviceActionGateway _deviceGateway;
  late final VoiceAssistantService _voiceService;
  Timer? _voiceRepeatTimer;
  bool _actionTaken = false;

  ReminderModel? get _activeReminder {
    if (widget.reminderOverride != null) return widget.reminderOverride;
    final state = ref.read(reminderProvider);
    return state.ringingReminder ??
        (state.dueReminders.isNotEmpty ? state.dueReminders.first : null) ??
        (state.reminders.isNotEmpty ? state.reminders.first : null);
  }

  @override
  void initState() {
    super.initState();
    _deviceGateway = ref.read(deviceActionGatewayProvider);
    _voiceService = ref.read(voiceAssistantServiceProvider);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    Future.microtask(() async {
      if (!mounted) return;
      await _deviceGateway.startAlarmRingtone();
      if (!mounted) return;
      await _speakReminder();
      _voiceRepeatTimer = Timer.periodic(const Duration(seconds: 12), (_) {
        if (mounted && !_actionTaken) {
          unawaited(_speakReminder());
        }
      });
    });
  }

  Future<void> _speakReminder() async {
    final reminder = _activeReminder;
    if (reminder == null || !reminder.voiceAnnouncementEnabled) return;
    final lang = ref.read(currentLanguageProvider);
    final l10n = NwL10n(lang);
    await _voiceService.speak(
      l10n.reminderSpokenAnnouncement(reminder.title, reminder.notes),
      lang,
    );
  }

  Future<void> _stopAudio() async {
    _voiceRepeatTimer?.cancel();
    await _deviceGateway.stopAlarmRingtone();
    await _voiceService.stop();
  }

  Future<void> _snooze(ReminderModel? reminder) async {
    if (_actionTaken) return;
    _actionTaken = true;
    await _stopAudio();
    if (reminder != null) {
      await ref
          .read(reminderProvider.notifier)
          .snoozeReminder(reminder.reminderId, snoozeMinutes: 10);
    } else {
      ref.read(reminderProvider.notifier).dismissRingingOverlay();
    }
    if (mounted) {
      await Navigator.of(context).maybePop();
    }
  }

  Future<void> _dismiss(ReminderModel? reminder) async {
    if (_actionTaken) return;
    _actionTaken = true;
    await _stopAudio();
    if (reminder != null) {
      await ref
          .read(reminderProvider.notifier)
          .acknowledgeReminder(reminder.reminderId);
    } else {
      ref.read(reminderProvider.notifier).dismissRingingOverlay();
    }
    if (mounted) {
      await Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _voiceRepeatTimer?.cancel();
    unawaited(_deviceGateway.stopAlarmRingtone());
    unawaited(_voiceService.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remState = ref.watch(reminderProvider);
    final reminder =
        widget.reminderOverride ??
        remState.ringingReminder ??
        (remState.dueReminders.isNotEmpty ? remState.dueReminders.first : null) ??
        (remState.reminders.isNotEmpty ? remState.reminders.first : null);

    return Scaffold(
      backgroundColor: AppColors.winterNavy,
      body: SafeArea(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.winterNavy,
                AppColors.primary,
                Color(0xFF0E2944),
              ],
            ),
          ),
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.22),
                  borderRadius: AppRadii.pillBorderRadius,
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.65),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      AppIcons.alarm,
                      color: AppColors.warning,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'MEDICINE & ROUTINE ALARM',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onPrimary,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.08).animate(
                  CurvedAnimation(
                    parent: _pulseController,
                    curve: Curves.easeInOut,
                  ),
                ),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.warning.withValues(alpha: 0.2),
                    border: Border.all(
                      color: AppColors.warning,
                      width: 3,
                    ),
                  ),
                  child: const Icon(
                    AppIcons.alarm,
                    size: 54,
                    color: AppColors.warning,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                reminder?.formattedTime ?? 'Now',
                style: AppTypography.displayLg.copyWith(
                  color: AppColors.onPrimary,
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                reminder?.title ?? 'Scheduled Medicine Reminder',
                textAlign: TextAlign.center,
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                reminder?.notes?.isNotEmpty == true
                    ? '${reminder!.notes} • Set by ${reminder.createdByContactName}'
                    : 'Scheduled (${reminder?.scheduleDaysLabel ?? 'Every day'}) • Set by ${reminder?.createdByContactName ?? 'Family Contact'}',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.winterFrostEnd,
                ),
              ),
              const Spacer(),
              NwButton(
                label: 'Snooze (10 Minutes)',
                icon: AppIcons.snooze,
                variant: NwButtonVariant.neutral,
                onPressed: () => unawaited(_snooze(reminder)),
              ),
              const SizedBox(height: AppSpacing.md),
              NwButton(
                label: 'Dismiss & Mark Taken',
                icon: AppIcons.checkCircle,
                variant: NwButtonVariant.successAction,
                onPressed: () => unawaited(_dismiss(reminder)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
