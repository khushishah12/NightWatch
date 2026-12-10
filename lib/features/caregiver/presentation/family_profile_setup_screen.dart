import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/validators.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_text_field.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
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

  late String _relationship;
  late String _alertMethod;
  bool _invitationAccepted = false;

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
    super.dispose();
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
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryContainer.withValues(
                                      alpha: 0.5,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.lg,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Invitation from Arthur Miller',
                                              style: AppTypography.labelMd
                                                  .copyWith(
                                                    color: AppColors
                                                        .onPrimaryContainer,
                                                  ),
                                            ),
                                            Text(
                                              'Father • Sent 10 mins ago',
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      FilledButton(
                                        onPressed: () {
                                          setState(
                                            () => _invitationAccepted = true,
                                          );
                                        },
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 40),
                                          backgroundColor: _invitationAccepted
                                              ? AppColors.successAction
                                              : AppColors.primary,
                                          foregroundColor: AppColors.onPrimary,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius:
                                                AppRadii.buttonBorderRadius,
                                          ),
                                          textStyle: AppTypography.labelSm,
                                        ),
                                        child: Text(
                                          _invitationAccepted
                                              ? 'Accepted'
                                              : 'Accept',
                                        ),
                                      ),
                                    ],
                                  ),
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
