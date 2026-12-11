import 'dart:async';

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
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';
import 'package:nightwatch/services/voice_command_service.dart';

/// Interactive bottom-right Voice Command Assistant modal for Elderly users
/// supporting natural-language calls (with name/number confirmation), automatic
/// family member addition, reminders, check-ins, and WinterShield navigation.
class VoiceCommandAssistantSheet extends ConsumerStatefulWidget {
  const VoiceCommandAssistantSheet({
    super.key,
    this.autoStartListening = true,
  });

  final bool autoStartListening;

  @override
  ConsumerState<VoiceCommandAssistantSheet> createState() =>
      _VoiceCommandAssistantSheetState();
}

class _VoiceCommandAssistantSheetState
    extends ConsumerState<VoiceCommandAssistantSheet> {
  final _commandService = const VoiceCommandService();
  final _textCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _relCtrl = TextEditingController(text: 'Family Member');
  final _phoneCtrl = TextEditingController();
  late final VoiceAssistantService _voiceService;

  bool _isListening = false;
  bool _pendingAddFamilyDetails = false;
  EmergencyContactItem? _pendingCallConfirmation;
  String _assistantReply =
      'Tap the microphone or say: "I want to call someone" or "I want to add a family member".';
  String _lastTranscript = '';

  @override
  void initState() {
    super.initState();
    _voiceService = ref.read(voiceAssistantServiceProvider);
    if (widget.autoStartListening) {
      Future.microtask(() => _listenVoiceCommand());
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _nameCtrl.dispose();
    _relCtrl.dispose();
    _phoneCtrl.dispose();
    unawaited(_voiceService.stop());
    super.dispose();
  }

  Future<void> _listenVoiceCommand() async {
    if (!mounted || _isListening) return;
    final language = ref.read(currentLanguageProvider);
    final voice = ref.read(voiceAssistantServiceProvider);
    setState(() => _isListening = true);
    final greeting = _pendingCallConfirmation != null
        ? 'Call ${_pendingCallConfirmation!.name} on ${_pendingCallConfirmation!.phoneNumber}? Say Yes to place the call.'
        : 'How can I help you?';
    await voice.speak(greeting, language);
    final heard = await ref.read(voiceAssistantGatewayProvider).listenForReply(
          language,
        );
    if (!mounted) return;
    setState(() => _isListening = false);
    if (heard.trim().isNotEmpty) {
      await _processCommandText(heard);
    }
  }

  Future<void> _processCommandText(String rawInput) async {
    final text = rawInput.trim();
    if (text.isEmpty) return;

    final language = ref.read(currentLanguageProvider);
    final voice = ref.read(voiceAssistantServiceProvider);

    setState(() {
      _lastTranscript = text;
    });

    // If awaiting Yes/No confirmation for placing a real phone call:
    if (_pendingCallConfirmation != null) {
      if (_commandService.isConfirmationYes(text)) {
        await _confirmAndPlaceCall();
        return;
      }
      if (_commandService.isConfirmationNo(text)) {
        setState(() {
          _pendingCallConfirmation = null;
          _assistantReply = 'Call cancelled.';
        });
        await voice.speak('Okay, cancelled the call.', language);
        return;
      }
    }

    final elderly = ref.read(elderlyUiProvider);
    final parsed = _commandService.parseCommand(
      text,
      emergencyContacts: elderly.emergencyContacts,
      familyConnections: elderly.familyConnections,
    );

    switch (parsed.type) {
      case VoiceCommandType.callContact:
        final contact = parsed.matchedContact;
        if (contact == null) {
          setState(() {
            _assistantReply =
                'No saved family phone numbers yet. Say "Add family member <Name> <Number>" first.';
          });
          await voice.speak(_assistantReply, language);
          return;
        }
        setState(() {
          _pendingCallConfirmation = contact;
          _pendingAddFamilyDetails = false;
          _assistantReply =
              'Found ${contact.name} (${contact.phoneNumber}). Confirm if you want me to call this number.';
        });
        await voice.speak(
          'Found ${contact.name}, number ${contact.phoneNumber}. Say Yes or tap Confirm Call.',
          language,
        );
        return;

      case VoiceCommandType.addFamilyMember:
        final name = parsed.extractedName ?? '';
        final rel = parsed.extractedRelation ?? 'Family Member';
        final phone = parsed.extractedPhone ?? '';
        if (name.isNotEmpty && phone.isNotEmpty) {
          ref.read(elderlyUiProvider.notifier).addFamilyMemberAndContact(
                name: name,
                relationship: rel,
                phoneNumber: phone,
              );
          setState(() {
            _pendingAddFamilyDetails = false;
            _pendingCallConfirmation = null;
            _assistantReply =
                'Automatically added $name ($rel, $phone) to your family contacts!';
          });
          await voice.speak(
            'Added $name to your family contacts.',
            language,
          );
        } else {
          _nameCtrl.text = name;
          _relCtrl.text = rel;
          _phoneCtrl.text = phone;
          setState(() {
            _pendingAddFamilyDetails = true;
            _pendingCallConfirmation = null;
            _assistantReply =
                'Ready to add a family member automatically. Speak or fill any missing name/number below.';
          });
          await voice.speak(
            'Please provide the family member name and phone number.',
            language,
          );
        }
        return;

      case VoiceCommandType.addMedicineReminder:
        final title = parsed.reminderTitle ?? 'Medicine';
        final hour = parsed.reminderHour ?? 9;
        final minute = parsed.reminderMinute ?? 0;
        await ref.read(reminderProvider.notifier).addReminder(
              title: title,
              category: ReminderCategory.medicine,
              hour: hour,
              minute: minute,
              createdByContactName: 'Voice Assistant',
            );
        setState(() {
          _assistantReply =
              'Scheduled medicine alarm "$title" at ${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')} ${hour >= 12 ? 'PM' : 'AM'}.';
        });
        await voice.speak(_assistantReply, language);
        return;

      case VoiceCommandType.confirmOkay:
        await ref.read(safetyEngineProvider.notifier).respondOkay();
        setState(() {
          _assistantReply = 'Recorded your "I\'m Okay" check-in.';
        });
        await voice.speak('Glad to hear you are okay.', language);
        return;

      case VoiceCommandType.triggerSos:
        if (!mounted) return;
        Navigator.of(context).pop();
        context.push(RoutePaths.elderlySos);
        return;

      case VoiceCommandType.openWinterShield:
        if (!mounted) return;
        Navigator.of(context).pop();
        context.push(RoutePaths.elderlyWinterShield);
        return;

      case VoiceCommandType.openRoutine:
        if (!mounted) return;
        Navigator.of(context).pop();
        context.go(RoutePaths.elderlyActivity);
        return;

      case VoiceCommandType.unknown:
        setState(() {
          _assistantReply =
              'Try saying: "Call <name>", "Add family member <Name> <Phone>", "Add medicine reminder <Name> at 8 PM", or "I\'m okay".';
        });
        await voice.speak(_assistantReply, language);
        return;
    }
  }

  Future<void> _confirmAndPlaceCall() async {
    final target = _pendingCallConfirmation;
    if (target == null) return;
    final language = ref.read(currentLanguageProvider);
    final placed = await ref
        .read(deviceActionGatewayProvider)
        .makePhoneCall(target.phoneNumber);
    if (!mounted) return;
    setState(() {
      _pendingCallConfirmation = null;
      _assistantReply = placed
          ? 'Calling ${target.name} (${target.phoneNumber})...'
          : 'Could not open phone call for ${target.phoneNumber}.';
    });
    await ref
        .read(voiceAssistantServiceProvider)
        .speak('Calling ${target.name} now.', language);
  }

  void _completePendingFamilyAdd() {
    final name = _nameCtrl.text.trim();
    final rel = _relCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _assistantReply = 'Please enter both name and phone number.');
      return;
    }
    ref.read(elderlyUiProvider.notifier).addFamilyMemberAndContact(
          name: name,
          relationship: rel.isEmpty ? 'Family Member' : rel,
          phoneNumber: phone,
        );
    setState(() {
      _pendingAddFamilyDetails = false;
      _assistantReply = 'Added $name ($phone) to your family contacts.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.md,
        AppSpacing.pageMargin,
        AppSpacing.pageMargin + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: _isListening
                      ? AppColors.secondaryAction
                      : AppColors.primaryContainer,
                  child: Icon(
                    AppIcons.mic,
                    color: _isListening
                        ? AppColors.onPrimary
                        : AppColors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'NightWatch Voice Assistant',
                    style: AppTypography.titleLg.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            NwCard(
              backgroundColor: AppColors.surfaceContainer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isListening ? 'Listening for voice command...' : _assistantReply,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (_lastTranscript.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'You said: "$_lastTranscript"',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_pendingCallConfirmation != null) ...[
              const SizedBox(height: AppSpacing.md),
              NwCard(
                backgroundColor: AppColors.successContainer,
                borderColor: AppColors.success,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Confirm Phone Call',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSuccessContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_pendingCallConfirmation!.name} • ${_pendingCallConfirmation!.relationship}',
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      _pendingCallConfirmation!.phoneNumber,
                      style: AppTypography.headlineMd.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: NwButton(
                            label: 'Cancel',
                            variant: NwButtonVariant.neutral,
                            onPressed: () => setState(
                              () => _pendingCallConfirmation = null,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: NwButton(
                            label: 'Yes, Call Now',
                            icon: AppIcons.call,
                            variant: NwButtonVariant.successAction,
                            onPressed: () => unawaited(_confirmAndPlaceCall()),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (_pendingAddFamilyDetails) ...[
              const SizedBox(height: AppSpacing.md),
              NwCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add Family Member Automatically',
                      style: AppTypography.titleMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _relCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Relationship',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    NwButton(
                      label: 'Save Family Member',
                      icon: AppIcons.personAdd,
                      onPressed: _completePendingFamilyAdd,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Or type a voice command',
                      hintText: 'e.g. Call Rohan / Add family member...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (val) {
                      _textCtrl.clear();
                      unawaited(_processCommandText(val));
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilledButton(
                  onPressed: () {
                    final val = _textCtrl.text;
                    _textCtrl.clear();
                    unawaited(_processCommandText(val));
                  },
                  child: const Text('Run'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            NwButton(
              label: _isListening ? 'Listening...' : 'Tap to Speak Command',
              icon: AppIcons.mic,
              onPressed: _isListening ? null : _listenVoiceCommand,
            ),
          ],
        ),
      ),
    );
  }
}
