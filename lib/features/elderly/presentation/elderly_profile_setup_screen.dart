import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/validators.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_text_field.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Elderly profile setup screen matching Stitch `elderly_profile_setup/code.html`.
class ElderlyProfileSetupScreen extends ConsumerStatefulWidget {
  const ElderlyProfileSetupScreen({super.key});

  @override
  ConsumerState<ElderlyProfileSetupScreen> createState() =>
      _ElderlyProfileSetupScreenState();
}

class _ElderlyProfileSetupScreenState
    extends ConsumerState<ElderlyProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _contactNameController;
  late final TextEditingController _contactRelController;
  late final TextEditingController _contactPhoneController;
  final _reminderTitleController = TextEditingController();
  final _reminderNotesController = TextEditingController();
  ReminderCategory _reminderCategory = ReminderCategory.medicine;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);
  late String _selectedLanguage;
  late String _selectedActivity;
  late TimeOfDay _wakeTime;
  late TimeOfDay _sleepTime;
  late TimeOfDay _checkInTime;

  static const List<String> _languages = AppConstants.supportedLanguages;
  static const List<String> _activityOptions = [
    'Light indoor movement & short walks',
    'Mostly at home / quiet routine',
    'Active daily walks & errands',
  ];

  @override
  void initState() {
    super.initState();
    final uiState = ref.read(elderlyUiProvider);
    final settings = ref.read(appSettingsProvider);
    final primaryContact = uiState.emergencyContacts.isNotEmpty
        ? uiState.emergencyContacts.first
        : null;

    _nameController = TextEditingController(text: uiState.profileName);
    _ageController = TextEditingController(text: uiState.ageOrYear);
    _contactNameController = TextEditingController(
      text: primaryContact?.name ?? '',
    );
    _contactRelController = TextEditingController(
      text: primaryContact?.relationship ?? 'Daughter',
    );
    _contactPhoneController = TextEditingController(
      text: primaryContact?.phoneNumber ?? '',
    );
    _selectedLanguage = _languages.contains(settings.preferredLanguage)
        ? settings.preferredLanguage
        : 'English';
    _selectedActivity = _activityOptions.contains(uiState.activityPreference)
        ? uiState.activityPreference
        : _activityOptions.first;
    final routine = ref.read(routineConfigProvider);
    _wakeTime = TimeOfDay(hour: routine.wakeHour, minute: routine.wakeMinute);
    _sleepTime = TimeOfDay(
      hour: routine.sleepHour,
      minute: routine.sleepMinute,
    );
    _checkInTime = TimeOfDay(
      hour: routine.morningCheckInHour,
      minute: routine.morningCheckInMinute,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _contactNameController.dispose();
    _contactRelController.dispose();
    _contactPhoneController.dispose();
    _reminderTitleController.dispose();
    _reminderNotesController.dispose();
    super.dispose();
  }

  Future<void> _addFamilyContactFromSetup() async {
    final name = _contactNameController.text.trim();
    final rel = _contactRelController.text.trim().isEmpty
        ? 'Family Member'
        : _contactRelController.text.trim();
    final phone = _contactPhoneController.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter family contact name and +91 mobile number.'),
        ),
      );
      return;
    }
    final isFirst = ref.read(elderlyUiProvider).emergencyContacts.isEmpty;
    ref.read(elderlyUiProvider.notifier).addEmergencyContact(
      name: name,
      relationship: rel,
      phoneNumber: phone,
    );
    await ref
        .read(localConnectionProvider.notifier)
        .addApprovedFamilyMemberFromOnboarding(
          caregiverName: name,
          relationship: rel,
          phoneNumber: phone,
          isPrimary: isFirst,
        );
    if (!mounted) return;
    _contactNameController.clear();
    _contactPhoneController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$name added to family connections & SOS contacts.')),
    );
  }

  Future<void> _addMedicineReminder() async {
    final title = _reminderTitleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a medicine or reminder title.')),
      );
      return;
    }
    final contacts = ref.read(elderlyUiProvider).emergencyContacts;
    final creator = _contactNameController.text.trim().isNotEmpty
        ? _contactNameController.text.trim()
        : (contacts.isNotEmpty ? contacts.first.name : 'Primary Family Contact');
    await ref.read(reminderProvider.notifier).addReminder(
      title: title,
      category: _reminderCategory,
      notes: _reminderNotesController.text.trim(),
      hour: _reminderTime.hour,
      minute: _reminderTime.minute,
      createdByContactName: creator,
    );
    if (!mounted) return;
    _reminderTitleController.clear();
    _reminderNotesController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reminder "$title" scheduled.')),
    );
  }

  Future<void> _pickTime({
    required bool isWake,
    bool isCheckIn = false,
  }) async {
    final initial = isCheckIn
        ? _checkInTime
        : (isWake ? _wakeTime : _sleepTime);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() {
      if (isCheckIn) {
        _checkInTime = picked;
      } else if (isWake) {
        _wakeTime = picked;
      } else {
        _sleepTime = picked;
      }
    });
  }

  Future<void> _saveAndContinue() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final currentRoutine = ref.read(routineConfigProvider);
    await ref
        .read(routineConfigProvider.notifier)
        .updateRoutine(
          currentRoutine.copyWith(
            wakeHour: _wakeTime.hour,
            wakeMinute: _wakeTime.minute,
            sleepHour: _sleepTime.hour,
            sleepMinute: _sleepTime.minute,
            morningCheckInHour: _checkInTime.hour,
            morningCheckInMinute: _checkInTime.minute,
            usualActivityPreference: UsualActivityPreference.fromIdOrLabel(
              _selectedActivity,
            ),
          ),
        );
    if (!mounted) return;
    ref.read(elderlyUiProvider.notifier).updateProfile(
      name: _nameController.text,
      ageOrYear: _ageController.text,
      activityPreference: _selectedActivity,
      wakeTime: _wakeTime.format(context),
      sleepTime: _sleepTime.format(context),
    );
    await ref
        .read(appSettingsProvider.notifier)
        .setPreferredLanguage(_selectedLanguage);
    final contactName = _contactNameController.text.trim();
    final contactPhone = _contactPhoneController.text.trim();
    if (contactName.isNotEmpty &&
        contactPhone.isNotEmpty &&
        !ref
            .read(elderlyUiProvider)
            .emergencyContacts
            .any((c) => c.phoneNumber == contactPhone)) {
      final rel = _contactRelController.text.trim().isEmpty
          ? 'Family Member'
          : _contactRelController.text.trim();
      final isFirst = ref.read(elderlyUiProvider).emergencyContacts.isEmpty;
      ref.read(elderlyUiProvider.notifier).addEmergencyContact(
        name: contactName,
        relationship: rel,
        phoneNumber: contactPhone,
      );
      await ref
          .read(localConnectionProvider.notifier)
          .addApprovedFamilyMemberFromOnboarding(
            caregiverName: contactName,
            relationship: rel,
            phoneNumber: contactPhone,
            isPrimary: isFirst,
          );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile and routine saved.')));
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.elderlyDashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    title: 'Your Profile',
                    trailing: TextButton(
                      onPressed: () => context.go(RoutePaths.elderlyDashboard),
                      child: Text(
                        'Skip',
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
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tell us a little about you',
                            style: AppTypography.headlineMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'This helps NightWatch learn your daily rhythm. You can skip any optional details.',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Profile Photo Card
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Row(
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryContainer,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.outlineVariant,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      _nameController.text.trim().isNotEmpty
                                          ? _nameController.text
                                                .trim()
                                                .substring(0, 1)
                                                .toUpperCase()
                                          : 'A',
                                      style: AppTypography.headlineMd.copyWith(
                                        color: AppColors.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text.rich(
                                        TextSpan(
                                          text: 'Profile Photo ',
                                          style: AppTypography.titleMd.copyWith(
                                            color: AppColors.onSurface,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: '(Optional)',
                                              style: AppTypography.bodyMd
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Photo picker preview selected.',
                                              ),
                                            ),
                                          );
                                        },
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 40),
                                          backgroundColor:
                                              AppColors.primaryContainer,
                                          foregroundColor:
                                              AppColors.onPrimaryContainer,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius:
                                                AppRadii.buttonBorderRadius,
                                          ),
                                          textStyle: AppTypography.labelMd,
                                        ),
                                        icon: const Icon(
                                          AppIcons.camera,
                                          size: 18,
                                        ),
                                        label: const Text('Choose Photo'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Personal Details
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Personal Details',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Full name',
                                  controller: _nameController,
                                  validator: (v) => Validators.requiredField(
                                    v,
                                    label: 'Full name',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: NwTextField(
                                        label: 'Age or birth year',
                                        controller: _ageController,
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Language',
                                            style: AppTypography.labelMd
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          DropdownButtonFormField<String>(
                                            initialValue: _selectedLanguage,
                                            isExpanded: true,
                                            items: _languages
                                                .map(
                                                  (lang) => DropdownMenuItem(
                                                    value: lang,
                                                    child: Text(lang),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (value) {
                                              if (value != null) {
                                                setState(
                                                  () =>
                                                      _selectedLanguage = value,
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Primary Family Contact & Family Members (Onboarding)
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Add Family Members & Primary Contact',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Add trusted Indian mobile contacts (+91) who will receive SOS/welfare alerts.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Family member name',
                                  controller: _contactNameController,
                                  hintText: 'Priya Kulkarni',
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Expanded(
                                      child: NwTextField(
                                        label: 'Relationship',
                                        controller: _contactRelController,
                                        hintText: 'Daughter / Son',
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: NwTextField(
                                        label: 'Mobile (+91)',
                                        controller: _contactPhoneController,
                                        hintText: '+91 98765 43210',
                                        keyboardType: TextInputType.phone,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                OutlinedButton.icon(
                                  onPressed: _addFamilyContactFromSetup,
                                  icon: const Icon(AppIcons.personAdd, size: 18),
                                  label: const Text('Add Family Member'),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Builder(
                                  builder: (context) {
                                    final added = ref
                                        .watch(elderlyUiProvider)
                                        .emergencyContacts;
                                    if (added.isEmpty) {
                                      return Text(
                                        'No family contacts added yet.',
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      );
                                    }
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final c in added)
                                          Text(
                                            '• ${c.name} (${c.relationship}) — ${c.phoneNumber}',
                                            style: AppTypography.bodySm.copyWith(
                                              color: AppColors.successAction,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Primary Contact Medicine & Daily Reminders
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Primary Contact: Medicine & Daily Reminders',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Ask the primary contact to enter medicine timings or daily reminders to announce aloud at the scheduled time.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                DropdownButtonFormField<ReminderCategory>(
                                  initialValue: _reminderCategory,
                                  isExpanded: true,
                                  items: ReminderCategory.values
                                      .map(
                                        (cat) => DropdownMenuItem(
                                          value: cat,
                                          child: Text(cat.label),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _reminderCategory = val);
                                    }
                                  },
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                NwTextField(
                                  label: 'Medicine or reminder title',
                                  controller: _reminderTitleController,
                                  hintText: 'Morning BP Tablet',
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                NwTextField(
                                  label: 'Dosage / note (optional)',
                                  controller: _reminderNotesController,
                                  hintText: '1 tablet with warm water after breakfast',
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                _TimeTile(
                                  label: 'Reminder time',
                                  value: _reminderTime.format(context),
                                  onTap: () async {
                                    final picked = await showTimePicker(
                                      context: context,
                                      initialTime: _reminderTime,
                                    );
                                    if (picked != null && mounted) {
                                      setState(() => _reminderTime = picked);
                                    }
                                  },
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                OutlinedButton.icon(
                                  onPressed: _addMedicineReminder,
                                  icon: const Icon(AppIcons.add, size: 18),
                                  label: const Text('Add Reminder'),
                                ),
                                Builder(
                                  builder: (context) {
                                    final reminders =
                                        ref.watch(reminderProvider).reminders;
                                    if (reminders.isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.xs,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          for (final rem in reminders)
                                            Text(
                                              '• ${rem.formattedTime} — ${rem.title} (${rem.category.label})',
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors.primary,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Usual Daily Routine
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    text: 'Usual Daily Routine ',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '(Optional)',
                                        style: AppTypography.bodyMd.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _TimeTile(
                                        label: 'Wake-up time',
                                        value: _wakeTime.format(context),
                                        onTap: () => _pickTime(isWake: true),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: _TimeTile(
                                        label: 'Sleep time',
                                        value: _sleepTime.format(context),
                                        onTap: () => _pickTime(isWake: false),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                _TimeTile(
                                  label: 'Expected daily check-in time',
                                  value: _checkInTime.format(context),
                                  onTap: () =>
                                      _pickTime(isWake: false, isCheckIn: true),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'Daily activity preference',
                                  style: AppTypography.labelMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                DropdownButtonFormField<String>(
                                  initialValue: _selectedActivity,
                                  isExpanded: true,
                                  items: _activityOptions
                                      .map(
                                        (opt) => DropdownMenuItem(
                                          value: opt,
                                          child: Text(
                                            opt,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() => _selectedActivity = value);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          NwButton(
                            label: 'Save and Continue',
                            onPressed: _saveAndContinue,
                          ),
                        ],
                      ),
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

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: onTap,
          borderRadius: AppRadii.inputBorderRadius,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(
              minHeight: AppSizing.inputMinHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.inputBorderRadius,
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
                const Icon(
                  AppIcons.schedule,
                  size: 18,
                  color: AppColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
