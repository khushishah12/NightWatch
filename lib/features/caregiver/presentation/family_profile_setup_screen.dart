import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Family profile setup screen matching Stitch `family_profile_setup/code.html`.
class FamilyProfileSetupScreen extends ConsumerStatefulWidget {
  const FamilyProfileSetupScreen({super.key});

  @override
  ConsumerState<FamilyProfileSetupScreen> createState() =>
      _FamilyProfileSetupScreenState();
}

class _FamilyProfileSetupScreenState
    extends ConsumerState<FamilyProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  final _codeController = TextEditingController();
  final _reminderTitleController = TextEditingController();
  final _reminderNotesController = TextEditingController();
  ReminderCategory _reminderCategory = ReminderCategory.medicine;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);

  late String _relationship;
  late String _alertMethod;

  static const List<String> _relationships = [
    'Daughter',
    'Son',
    'Spouse',
    'Relative',
  ];
  static const List<String> _alertMethods = [
    'Push + Call',
    'Push + SMS',
    'Push only',
  ];

  @override
  void initState() {
    super.initState();
    final ui = ref.read(caregiverUiProvider);
    _nameController = TextEditingController(text: ui.profileName);
    _phoneController = TextEditingController(text: ui.phoneNumber);
    _emailController = TextEditingController(text: ui.email);
    _relationship = _relationships.contains(ui.relationship)
        ? ui.relationship
        : _relationships.first;
    _alertMethod = _alertMethods.contains(ui.alertMethod)
        ? ui.alertMethod
        : _alertMethods.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _codeController.dispose();
    _reminderTitleController.dispose();
    _reminderNotesController.dispose();
    super.dispose();
  }

  Future<void> _addReminderForLovedOne() async {
    final title = _reminderTitleController.text.trim();
    if (title.isEmpty) return;
    await ref.read(reminderProvider.notifier).addReminder(
          title: title,
          category: _reminderCategory,
          notes: _reminderNotesController.text.trim(),
          hour: _reminderTime.hour,
          minute: _reminderTime.minute,
          createdByContactName: _nameController.text.trim().isNotEmpty
              ? _nameController.text.trim()
              : 'Primary Contact',
        );
    if (!mounted) return;
    _reminderTitleController.clear();
    _reminderNotesController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reminder "$title" saved for your loved one.')),
    );
  }

  void _saveAndContinue() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ref.read(caregiverUiProvider.notifier).updateProfile(
      name: _nameController.text,
      phone: _phoneController.text,
      email: _emailController.text,
      relationship: _relationship,
      alertMethod: _alertMethod,
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Caregiver profile updated.')));
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.caregiverDashboard);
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
                        context.go(RoutePaths.caregiverDashboard);
                      }
                    },
                    title: 'Family Setup',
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
                            'Set up your caregiver profile',
                            style: AppTypography.headlineMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Tell us who you are and how you\'d like to receive updates about your loved one.',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Your Details
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your Details',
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
                                NwTextField(
                                  label: 'Phone number',
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  validator: Validators.phoneNumber,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Email',
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  validator: Validators.email,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Relationship',
                                            style: AppTypography.labelMd
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          DropdownButtonFormField<String>(
                                            initialValue: _relationship,
                                            isExpanded: true,
                                            items: _relationships
                                                .map(
                                                  (r) => DropdownMenuItem(
                                                    value: r,
                                                    child: Text(r),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (value) {
                                              if (value != null) {
                                                setState(
                                                  () => _relationship = value,
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Alert method',
                                            style: AppTypography.labelMd
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          DropdownButtonFormField<String>(
                                            initialValue: _alertMethod,
                                            isExpanded: true,
                                            items: _alertMethods
                                                .map(
                                                  (m) => DropdownMenuItem(
                                                    value: m,
                                                    child: Text(
                                                      m,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (value) {
                                              if (value != null) {
                                                setState(
                                                  () => _alertMethod = value,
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

                          // Connect a Loved One
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Connect a Loved One',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Enter a connection code from your loved one\'s phone, or accept a pending invitation.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _codeController,
                                        textCapitalization:
                                            TextCapitalization.characters,
                                        style: AppTypography.monoMd,
                                        decoration: const InputDecoration(
                                          hintText: 'NW-4829',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    FilledButton(
                                      onPressed: () => context.push(
                                        RoutePaths.caregiverAddLovedOne,
                                      ),
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 48),
                                        backgroundColor:
                                            AppColors.secondaryAction,
                                        foregroundColor:
                                            AppColors.onSecondaryAction,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius:
                                              AppRadii.buttonBorderRadius,
                                        ),
                                        textStyle: AppTypography.labelMd,
                                      ),
                                      child: const Text('Send Request'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Builder(
                                  builder: (context) {
                                    final connState =
                                        ref.watch(localConnectionProvider);
                                    if (connState.outgoingRequests.isEmpty) {
                                      return Text(
                                        'No connected loved ones or pending requests yet. Enter a local code above or use Add Loved One.',
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      );
                                    }
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final req in connState
                                            .outgoingRequests
                                            .take(2))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: AppSpacing.xs,
                                            ),
                                            child: Text(
                                              '• ${req.elderlyName} — ${req.status.label}',
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors.onSurface,
                                                  ),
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

                          // Primary Contact Medicine / Other Reminders Setup
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Add Medicine or Daily Reminders',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Schedule medicines or wellness reminders to be spoken aloud to your loved one at the chosen time.',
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
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _reminderCategory = v);
                                    }
                                  },
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                NwTextField(
                                  label: 'Medicine or reminder name',
                                  controller: _reminderTitleController,
                                  hintText: 'Evening Diabetes Medicine',
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                NwTextField(
                                  label: 'Instructions (optional)',
                                  controller: _reminderNotesController,
                                  hintText: 'Take 1 tablet after dinner',
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          final picked = await showTimePicker(
                                            context: context,
                                            initialTime: _reminderTime,
                                          );
                                          if (picked != null && mounted) {
                                            setState(
                                              () => _reminderTime = picked,
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          AppIcons.schedule,
                                          size: 18,
                                        ),
                                        label: Text(
                                          'Time: ${_reminderTime.format(context)}',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    FilledButton.tonal(
                                      onPressed: _addReminderForLovedOne,
                                      child: const Text('Add Reminder'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          NwButton(
                            label: 'Continue to Dashboard',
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
