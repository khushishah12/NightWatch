import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/services/safety_monitoring_service.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';

/// Welfare check prompt screen matching Stitch `welfare_check_prompt/code.html`
/// connected to [SafetyEngineNotifier].
class WelfareCheckPromptScreen extends ConsumerStatefulWidget {
  const WelfareCheckPromptScreen({super.key});

  @override
  ConsumerState<WelfareCheckPromptScreen> createState() =>
      _WelfareCheckPromptScreenState();
}

class _WelfareCheckPromptScreenState
    extends ConsumerState<WelfareCheckPromptScreen> {
  static const int _fallbackSeconds = 165;
  int _remainingSeconds = _fallbackSeconds;
  Timer? _timer;
  bool _callingFamily = false;
  bool _localOkay = false;
  bool _localNeedsHelp = false;
  bool _listeningVoice = false;
  String? _lastVoiceTranscript;
  late final VoiceAssistantService _voiceAssistant;

  @override
  void initState() {
    super.initState();
    _voiceAssistant = ref.read(voiceAssistantServiceProvider);
    Future.microtask(() async {
      if (!mounted) return;
      final safetyState = ref.read(safetyEngineProvider);
      if (safetyState.activeWelfarePrompt == null) {
        await ref
            .read(safetyEngineProvider.notifier)
            .openWelfarePromptForEvent();
      }
      if (!mounted) return;
      final session = ref.read(safetyEngineProvider).activeWelfarePrompt;
      if (session != null) {
        setState(() {
          _remainingSeconds = session.remainingSecondsAt(DateTime.now());
        });
      }
      unawaited(_runVoiceCheckIn());
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final session = ref.read(safetyEngineProvider).activeWelfarePrompt;
      if (session != null && !session.isPending) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        ref.read(safetyEngineProvider.notifier).checkWelfareTimeout();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_voiceAssistant.stop());
    super.dispose();
  }

  Future<void> _runVoiceCheckIn() async {
    if (!mounted || _localOkay || _localNeedsHelp) return;
    final language = ref.read(currentLanguageProvider);
    setState(() => _listeningVoice = true);
    try {
      final result = await ref
          .read(voiceAssistantServiceProvider)
          .askAndListenWelfareCheck(language);
      if (!mounted || _localOkay || _localNeedsHelp) return;
      setState(() {
        _listeningVoice = false;
        _lastVoiceTranscript = result.transcript.isEmpty
            ? null
            : result.transcript;
      });
      switch (result.intent) {
        case VoiceReplyIntent.okay:
          await _confirmOkay();
        case VoiceReplyIntent.needsHelp:
          await _requestHelp();
        case VoiceReplyIntent.callFamily:
          await _callFamily();
        case VoiceReplyIntent.unknown:
          break;
      }
    } catch (_) {
      if (mounted) setState(() => _listeningVoice = false);
    }
  }

  String get _formattedTimer {
    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _confirmOkay() async {
    _timer?.cancel();
    await ref.read(safetyEngineProvider.notifier).respondOkay();
    if (!mounted) return;
    final l10n = ref.read(l10nProvider);
    final lang = ref.read(currentLanguageProvider);
    unawaited(
      ref.read(voiceAssistantServiceProvider).speak(l10n.confirmedOkayVoice, lang),
    );
    setState(() {
      _localOkay = true;
      _localNeedsHelp = false;
      _callingFamily = false;
      _listeningVoice = false;
    });
  }

  Future<void> _requestHelp() async {
    _timer?.cancel();
    await ref.read(safetyEngineProvider.notifier).respondNeedsHelp();
    if (!mounted) return;
    setState(() {
      _localNeedsHelp = true;
      _localOkay = false;
    });
  }

  Future<void> _callFamily() async {
    await ref.read(safetyEngineProvider.notifier).respondCallFamily();
    if (!mounted) return;
    setState(() => _callingFamily = true);
  }

  @override
  Widget build(BuildContext context) {
    final elderlyState = ref.watch(elderlyUiProvider);
    final safetyState = ref.watch(safetyEngineProvider);
    final l10n = ref.watch(l10nProvider);
    final session = safetyState.activeWelfarePrompt;
    final outcome = session?.outcome;

    final confirmedOkay =
        _localOkay || outcome == WelfarePromptOutcome.respondedOkay;
    final needsHelp = _localNeedsHelp || outcome == WelfarePromptOutcome.needsHelp;
    final timedOut = outcome == WelfarePromptOutcome.unansweredExpired;

    final firstName = elderlyState.profileName.split(' ').first;
    final primaryContact = elderlyState.emergencyContacts.isNotEmpty
        ? '${elderlyState.emergencyContacts.first.name} (${elderlyState.emergencyContacts.first.relationship})'
        : 'Sarah Miller (Daughter)';
    final primaryShort = elderlyState.emergencyContacts.isNotEmpty
        ? elderlyState.emergencyContacts.first.name
        : 'Sarah Miller';

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizing.maxPhoneContentWidth,
            ),
            child: Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  NwTopBar(
                    onBack: () {
                      ref
                          .read(safetyEngineProvider.notifier)
                          .clearCompletedPrompt();
                      context.go(RoutePaths.elderlyDashboard);
                    },
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: timedOut || needsHelp
                            ? AppColors.criticalContainer
                            : AppColors.warningContainer,
                        borderRadius: AppRadii.pillBorderRadius,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppIcons.timer,
                            size: 18,
                            color: timedOut || needsHelp
                                ? AppColors.onCriticalContainer
                                : AppColors.onWarningContainer,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formattedTimer,
                            style: AppTypography.monoMd.copyWith(
                              color: timedOut || needsHelp
                                  ? AppColors.onCriticalContainer
                                  : AppColors.onWarningContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: confirmedOkay
                            ? _buildConfirmedView(firstName)
                            : (needsHelp
                                  ? _buildHelpQueuedView(
                                      elderlyState.emergencyContacts,
                                    )
                                  : (timedOut
                                        ? _buildTimedOutView(primaryShort)
                                        : _buildPromptView(l10n))),
                      ),
                    ),
                  ),
                  if (!confirmedOkay && !needsHelp && !timedOut)
                    Text(
                      _callingFamily
                          ? 'Calling $primaryContact on your phone...'
                          : 'If you don\'t respond before the timer ends, NightWatch will gently notify $primaryShort.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromptView(NwL10n l10n) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: AppColors.warning.withValues(alpha: 0.4),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.warningContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _listeningVoice
                      ? AppIcons.notificationsActive
                      : AppIcons.wavingHand,
                  size: 42,
                  color: AppColors.onWarningContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.welfareVoiceQuestion,
                textAlign: TextAlign.center,
                style: AppTypography.displayLgMobile.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _listeningVoice
                    ? l10n.listeningStatus
                    : l10n.welfareVoiceInstruction,
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(color: AppColors.onSurface),
              ),
              if (_lastVoiceTranscript != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Heard: "$_lastVoiceTranscript"',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _listeningVoice ? null : _runVoiceCheckIn,
                icon: const Icon(AppIcons.notificationsActive, size: 18),
                label: Text(_listeningVoice ? 'Listening...' : 'Speak Reply'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        NwButton(
          label: l10n.imOkayLabel,
          variant: NwButtonVariant.successAction,
          icon: AppIcons.checkCircle,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: _confirmOkay,
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: l10n.needHelpLabel,
          variant: NwButtonVariant.criticalAction,
          icon: AppIcons.supportAgent,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: _requestHelp,
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: l10n.callFamilyLabel,
          variant: NwButtonVariant.outlined,
          icon: AppIcons.call,
          minHeight: 60,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg.copyWith(color: AppColors.primary),
          onPressed: _callFamily,
        ),
      ],
    );
  }

  Widget _buildConfirmedView(String firstName) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: AppColors.success.withValues(alpha: 0.4),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.successContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.verified,
                  size: 44,
                  color: AppColors.onSuccessContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Thank you, $firstName!',
                textAlign: TextAlign.center,
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'We\'ve recorded that you\'re okay. No family alert was sent.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        NwButton(
          label: 'Return to Home',
          minHeight: 60,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () {
            ref.read(safetyEngineProvider.notifier).clearCompletedPrompt();
            context.go(RoutePaths.elderlyDashboard);
          },
        ),
      ],
    );
  }

  Widget _buildHelpQueuedView(List<EmergencyContactItem> contacts) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: AppColors.critical.withValues(alpha: 0.5),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.criticalContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.emergency,
                  size: 44,
                  color: AppColors.onCriticalContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Help Request Recorded',
                textAlign: TextAlign.center,
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'A high-priority safety event has been saved and queued for your family notifications.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final contact in contacts) ...[
          NwCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.secondaryContainer,
                  child: Text(
                    contact.initials,
                    style: AppTypography.titleMd.copyWith(
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                      Text(
                        '${contact.relationship} • ${contact.phoneNumber}',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => setState(() => _callingFamily = true),
                  icon: const Icon(AppIcons.call, size: 18),
                  label: const Text('Call'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.sm),
        NwButton(
          label: 'Open Emergency SOS',
          variant: NwButtonVariant.criticalAction,
          icon: AppIcons.emergency,
          onPressed: () => context.push(RoutePaths.elderlySos),
        ),
      ],
    );
  }

  Widget _buildTimedOutView(String primaryShort) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: AppColors.warning.withValues(alpha: 0.6),
          child: Column(
            children: [
              const Icon(
                AppIcons.notificationsActive,
                size: 48,
                color: AppColors.onWarningContainer,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Check-in Unanswered',
                textAlign: TextAlign.center,
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'The response window ended without a reply. NightWatch marked this for caregiver attention and queued a local notification for $primaryShort.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        NwButton(
          label: 'I\'m Okay Now',
          variant: NwButtonVariant.successAction,
          onPressed: _confirmOkay,
        ),
      ],
    );
  }
}
