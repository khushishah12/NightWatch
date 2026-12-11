import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_brand_mark.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.stepLabel,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.containerColor,
  });

  final String stepLabel;
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final Color containerColor;
}

/// 3-slide onboarding flow matching Stitch `onboarding_introduction/code.html`
/// with direct landing-page setup for Family Contacts, Daily Routine (Mon–Sun),
/// and Medicine / Daily Reminders across Monday–Sunday (Requirement 7).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  // Slide 1: Family Member contact controllers
  final _contactNameCtrl = TextEditingController();
  final _contactRelationCtrl = TextEditingController(text: 'Son / Daughter');
  final _contactPhoneCtrl = TextEditingController();
  String? _contactFeedback;

  // Slide 2: Daily Routine setup (with Mon–Sun active days)
  int _wakeHour = 7;
  int _sleepHour = 22;
  UsualActivityPreference _activityPref = UsualActivityPreference.lightMovement;
  Set<int> _routineDays = {1, 2, 3, 4, 5, 6, 7};
  String? _routineFeedback;

  // Slide 3: Medicine & Routine Reminders (with Mon–Sun selectable days)
  final _medTitleCtrl = TextEditingController();
  int _medHour = 9;
  int _medMinute = 0;
  final Set<int> _medDays = {1, 2, 3, 4, 5, 6, 7};
  String? _medFeedback;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      stepLabel: '1 of 3',
      title: 'Stay aware of unusual activity.',
      description:
          'Uses your phone\'s built-in motion patterns and lets you add trusted Indian family contacts right away.',
      icon: AppIcons.sensors,
      accentColor: AppColors.primary,
      containerColor: AppColors.primaryContainer,
    ),
    _OnboardingSlideData(
      stepLabel: '2 of 3',
      title: 'Receive simple safety check-ins.',
      description:
          'Configure wake, sleep & weekday/weekend routines so NightWatch never interrupts bath or sleep time.',
      icon: AppIcons.thumbUp,
      accentColor: AppColors.successAction,
      containerColor: AppColors.successContainer,
    ),
    _OnboardingSlideData(
      stepLabel: '3 of 3',
      title: 'Keep family connected when it matters.',
      description:
          'Schedule medicine or daily alarms for specific days (Monday to Sunday) right on setup.',
      icon: AppIcons.familyRestroom,
      accentColor: AppColors.secondaryAction,
      containerColor: AppColors.secondaryContainer,
    ),
  ];

  static const _dayLabels = <int, String>{
    DateTime.monday: 'Mon',
    DateTime.tuesday: 'Tue',
    DateTime.wednesday: 'Wed',
    DateTime.thursday: 'Thu',
    DateTime.friday: 'Fri',
    DateTime.saturday: 'Sat',
    DateTime.sunday: 'Sun',
  };

  @override
  void initState() {
    super.initState();
    final currentRoutine = ref.read(routineConfigProvider);
    _wakeHour = currentRoutine.wakeHour;
    _sleepHour = currentRoutine.sleepHour;
    _activityPref = currentRoutine.usualActivityPreference;
    _routineDays = currentRoutine.activeDaysOfWeek.toSet();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _contactNameCtrl.dispose();
    _contactRelationCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _medTitleCtrl.dispose();
    super.dispose();
  }

  void _addOnboardingContact() {
    final name = _contactNameCtrl.text.trim();
    final rel = _contactRelationCtrl.text.trim();
    final phone = _contactPhoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _contactFeedback = 'Enter family name & phone number.');
      return;
    }
    ref.read(elderlyUiProvider.notifier).addFamilyMemberAndContact(
          name: name,
          relationship: rel.isEmpty ? 'Family' : rel,
          phoneNumber: phone,
        );
    _contactNameCtrl.clear();
    _contactPhoneCtrl.clear();
    setState(() => _contactFeedback = 'Added $name ($phone) to family contacts.');
  }

  Future<void> _saveOnboardingRoutine({bool silent = false}) async {
    final sortedDays = (_routineDays.isEmpty ? {1, 2, 3, 4, 5, 6, 7} : _routineDays)
        .toList()
      ..sort();
    final current = ref.read(routineConfigProvider);
    final next = current.copyWith(
      wakeHour: _wakeHour,
      sleepHour: _sleepHour,
      usualActivityPreference: _activityPref,
      activeDaysOfWeek: sortedDays,
    );
    await ref.read(routineConfigProvider.notifier).updateRoutine(next);
    if (!silent && mounted) {
      setState(
        () => _routineFeedback =
            'Saved routine ($_wakeHour:00–$_sleepHour:00 on ${sortedDays.length} days).',
      );
    }
  }

  Future<void> _addOnboardingMedicineReminder() async {
    final title = _medTitleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _medFeedback = 'Enter medicine or reminder name.');
      return;
    }
    final sortedDays = (_medDays.isEmpty ? {1, 2, 3, 4, 5, 6, 7} : _medDays)
        .toList()
      ..sort();
    await ref.read(reminderProvider.notifier).addReminder(
          title: title,
          category: ReminderCategory.medicine,
          hour: _medHour,
          minute: _medMinute,
          daysOfWeek: sortedDays,
          createdByContactName: 'Onboarding Setup',
        );
    _medTitleCtrl.clear();
    if (mounted) {
      setState(() => _medFeedback = 'Scheduled "$title" alarm.');
    }
  }

  Future<void> _finishOnboarding({bool saveRoutine = false}) async {
    if (saveRoutine) {
      await _saveOnboardingRoutine(silent: true);
    }
    await ref.read(appSettingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(RoutePaths.login);
  }

  void _nextSlide() {
    if (_currentIndex < _slides.length - 1) {
      if (_currentIndex == 1) {
        unawaited(_saveOnboardingRoutine(silent: true));
      }
      _pageController.animateToPage(
        _currentIndex + 1,
        duration: AppMotion.surfaceEnter,
        curve: AppMotion.enterCurve,
      );
    } else {
      unawaited(_finishOnboarding(saveRoutine: true));
    }
  }

  Widget _buildSlideInteractiveSetup(int index) {
    if (index == 0) {
      final elderlyUi = ref.watch(elderlyUiProvider);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Add Family Member Contact',
            style: AppTypography.labelMd.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _contactNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Family Member Name (e.g. Rohan)',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _contactRelationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Relation',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _contactPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone (+91...)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: _addOnboardingContact,
            icon: const Icon(AppIcons.personAdd, size: 18),
            label: const Text('Add Family Contact'),
          ),
          if (_contactFeedback != null)
            Text(
              _contactFeedback!,
              style: AppTypography.bodySm.copyWith(color: AppColors.successAction),
            ),
          if (elderlyUi.emergencyContacts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: elderlyUi.emergencyContacts
                  .take(3)
                  .map(
                    (c) => Chip(
                      label: Text('${c.name} (${c.phoneNumber})'),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      );
    }

    if (index == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Configure Daily Routine (Mon–Sun)',
            style: AppTypography.labelMd.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _wakeHour,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Wake Hour',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (var h = 5; h <= 10; h++)
                      DropdownMenuItem(
                        value: h,
                        child: Text(
                          '$h:00 AM',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _wakeHour = v);
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _sleepHour,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Sleep Hour',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (var h = 20; h <= 23; h++)
                      DropdownMenuItem(
                        value: h,
                        child: Text(
                          '${h - 12}:00 PM',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _sleepHour = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<UsualActivityPreference>(
            initialValue: _activityPref,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Activity Level',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: UsualActivityPreference.values
                .map(
                  (p) => DropdownMenuItem(
                    value: p,
                    child: Text(p.label, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _activityPref = v);
            },
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: _dayLabels.entries.map((e) {
              final selected = _routineDays.contains(e.key);
              return FilterChip(
                label: Text(e.value),
                selected: selected,
                visualDensity: VisualDensity.compact,
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _routineDays.add(e.key);
                    } else if (_routineDays.length > 1) {
                      _routineDays.remove(e.key);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () => unawaited(_saveOnboardingRoutine()),
            icon: const Icon(AppIcons.schedule, size: 18),
            label: const Text('Save Daily Routine'),
          ),
          if (_routineFeedback != null)
            Text(
              _routineFeedback!,
              style: AppTypography.bodySm.copyWith(color: AppColors.successAction),
            ),
        ],
      );
    }

    // Slide 3: Medicine & Routine Reminders across Monday..Sunday
    final remState = ref.watch(reminderProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Add Medicine / Daily Alarm (Mon–Sun)',
          style: AppTypography.labelMd.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _medTitleCtrl,
          decoration: const InputDecoration(
            labelText: 'Medicine / Reminder (e.g. BP Tablet)',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _medHour,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Hour',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (var h = 0; h < 24; h++)
                    DropdownMenuItem(
                      value: h,
                      child: Text(
                        '${h % 12 == 0 ? 12 : h % 12} ${h >= 12 ? 'PM' : 'AM'}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _medHour = v);
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _medMinute,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Minute',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: const [0, 15, 30, 45]
                    .map(
                      (m) => DropdownMenuItem(
                        value: m,
                        child: Text(':${m.toString().padLeft(2, '0')}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _medMinute = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: _dayLabels.entries.map((e) {
            final selected = _medDays.contains(e.key);
            return FilterChip(
              label: Text(e.value),
              selected: selected,
              visualDensity: VisualDensity.compact,
              onSelected: (val) {
                setState(() {
                  if (val) {
                    _medDays.add(e.key);
                  } else if (_medDays.length > 1) {
                    _medDays.remove(e.key);
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => unawaited(_addOnboardingMedicineReminder()),
          icon: const Icon(AppIcons.alarm, size: 18),
          label: const Text('Add Medicine Alarm'),
        ),
        if (_medFeedback != null)
          Text(
            _medFeedback!,
            style: AppTypography.bodySm.copyWith(color: AppColors.successAction),
          ),
        if (remState.reminders.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: remState.reminders
                .take(3)
                .map(
                  (r) => Chip(
                    label: Text(
                      '${r.title} (${r.formattedTime} • ${r.scheduleDaysLabel})',
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLastSlide = _currentIndex == _slides.length - 1;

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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const NwBrandMark(
                        size: 36,
                        iconSize: 20,
                        borderRadius: AppRadii.md,
                        showTitle: true,
                        horizontal: true,
                      ),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: Text(
                          'Skip',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Safety should never depend on being alone.',
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'NightWatch helps you stay connected with family, set daily routines, and schedule medicine alarms.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 410,
                                  child: PageView.builder(
                                    controller: _pageController,
                                    itemCount: _slides.length,
                                    onPageChanged: (index) {
                                      setState(() => _currentIndex = index);
                                    },
                                    itemBuilder: (context, index) {
                                      final slide = _slides[index];
                                      return SingleChildScrollView(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              height: 108,
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                color: slide.containerColor,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadii.lg,
                                                    ),
                                                border: Border.all(
                                                  color:
                                                      AppColors.outlineVariant,
                                                ),
                                              ),
                                              child: Center(
                                                child: Container(
                                                  width: 64,
                                                  height: 64,
                                                  decoration: BoxDecoration(
                                                    color: AppColors.surfaceCard,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: AppColors
                                                          .outlineVariant,
                                                    ),
                                                  ),
                                                  child: Icon(
                                                    slide.icon,
                                                    size: 32,
                                                    color: slide.accentColor,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: AppSpacing.sm),
                                            Text(
                                              slide.stepLabel,
                                              style: AppTypography.labelSm
                                                  .copyWith(
                                                    color:
                                                        AppColors.secondaryAction,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              slide.title,
                                              style: AppTypography.titleLg
                                                  .copyWith(
                                                    color: AppColors.onSurface,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              slide.description,
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                            _buildSlideInteractiveSetup(index),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(_slides.length, (i) {
                                    final active = i == _currentIndex;
                                    return GestureDetector(
                                      onTap: () {
                                        _pageController.animateToPage(
                                          i,
                                          duration: AppMotion.surfaceEnter,
                                          curve: AppMotion.enterCurve,
                                        );
                                      },
                                      child: AnimatedContainer(
                                        duration: AppMotion.stateChange,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        width: active ? 24 : 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: active
                                              ? AppColors.primary
                                              : AppColors.outline,
                                          borderRadius:
                                              AppRadii.pillBorderRadius,
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  NwButton(
                    label: isLastSlide ? 'Get Started' : 'Next',
                    variant: isLastSlide
                        ? NwButtonVariant.secondaryAction
                        : NwButtonVariant.primary,
                    trailingIcon: AppIcons.forward,
                    onPressed: _nextSlide,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
