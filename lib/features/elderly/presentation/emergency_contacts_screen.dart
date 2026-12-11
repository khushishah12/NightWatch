import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/validators.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/features/shared/widgets/nw_state_views.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Emergency contact management screen matching Stitch `emergency_contact_management/code.html`.
class EmergencyContactsScreen extends ConsumerStatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  ConsumerState<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState
    extends ConsumerState<EmergencyContactsScreen> {
  bool _showAddForm = false;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _relController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _relController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveNewContact() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final name = _nameController.text.trim();
    final rel = _relController.text.trim();
    final phone = _phoneController.text.trim();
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
    _nameController.clear();
    _relController.clear();
    _phoneController.clear();
    setState(() => _showAddForm = false);
  }

  Future<void> _confirmRemove(String id, String name) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Remove $name?',
      message:
          'They will no longer receive automatic emergency alerts when you press SOS.',
      confirmLabel: 'Remove Contact',
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    ref.read(elderlyUiProvider.notifier).removeEmergencyContact(id);
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(elderlyUiProvider).emergencyContacts;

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
                        context.go(RoutePaths.elderlySettings);
                      }
                    },
                    title: 'Emergency Contacts',
                    trailing: IconButton(
                      tooltip: 'Add emergency contact',
                      onPressed: () {
                        setState(() => _showAddForm = !_showAddForm);
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        minimumSize: const Size(44, 44),
                      ),
                      icon: Icon(_showAddForm ? AppIcons.close : AppIcons.add),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NightWatch contacts people in the priority order below if you press SOS or miss a safety check-in.',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        if (_showAddForm) ...[
                          NwCard(
                            borderRadius: AppRadii.xl,
                            borderColor: AppColors.primary.withValues(
                              alpha: 0.3,
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Add Emergency Contact',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  TextFormField(
                                    controller: _nameController,
                                    decoration: const InputDecoration(
                                      hintText: 'Full name',
                                    ),
                                    validator: (v) => Validators.requiredField(
                                      v,
                                      label: 'Name',
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _relController,
                                          decoration: const InputDecoration(
                                            hintText: 'Relationship',
                                          ),
                                          validator: (v) =>
                                              Validators.requiredField(
                                                v,
                                                label: 'Relationship',
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _phoneController,
                                          keyboardType: TextInputType.phone,
                                          decoration: const InputDecoration(
                                            hintText: '+91 98765 43210',
                                          ),
                                          validator: Validators.phoneNumber,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: _saveNewContact,
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 44),
                                            textStyle: AppTypography.labelMd,
                                          ),
                                          child: const Text('Save Contact'),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () {
                                            setState(
                                              () => _showAddForm = false,
                                            );
                                          },
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 44),
                                            backgroundColor:
                                                AppColors.surfaceContainer,
                                            foregroundColor:
                                                AppColors.onSurface,
                                            textStyle: AppTypography.labelMd,
                                          ),
                                          child: const Text('Cancel'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],

                        if (contacts.isEmpty)
                          NwEmptyState(
                            title: 'No emergency contacts added',
                            subtitle:
                                'Add at least one trusted family member or neighbor so NightWatch knows who to alert.',
                            actionLabel: 'Add Contact',
                            onAction: () => setState(() => _showAddForm = true),
                          )
                        else
                          for (final contact in contacts) ...[
                            NwCard(
                              borderRadius: AppRadii.xl,
                              borderColor: contact.priority == 1
                                  ? AppColors.primary.withValues(alpha: 0.4)
                                  : AppColors.outlineVariant,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: contact.priority == 1
                                                ? AppColors.primaryContainer
                                                : AppColors.surfaceContainer,
                                            borderRadius:
                                                AppRadii.pillBorderRadius,
                                          ),
                                          child: Text(
                                            contact.priority == 1
                                                ? 'Priority 1 • Primary'
                                                : 'Priority ${contact.priority}',
                                            style: AppTypography.labelSm
                                                .copyWith(
                                                  color: contact.priority == 1
                                                      ? AppColors
                                                            .onPrimaryContainer
                                                      : AppColors
                                                            .onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: AppSpacing.xs),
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
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (contact.priority != 1)
                                        TextButton(
                                          onPressed: () {
                                            ref
                                                .read(
                                                  elderlyUiProvider.notifier,
                                                )
                                                .makePrimaryContact(contact.id);
                                          },
                                          style: TextButton.styleFrom(
                                            backgroundColor:
                                                AppColors.primaryContainer,
                                            foregroundColor:
                                                AppColors.onPrimaryContainer,
                                            minimumSize: const Size(0, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.sm,
                                            ),
                                            shape: const RoundedRectangleBorder(
                                              borderRadius:
                                                  AppRadii.buttonBorderRadius,
                                            ),
                                          ),
                                          child: Text(
                                            'Make Primary',
                                            style: AppTypography.labelSm,
                                          ),
                                        ),
                                      IconButton(
                                        tooltip: 'Remove ${contact.name}',
                                        onPressed: () => _confirmRemove(
                                          contact.id,
                                          contact.name,
                                        ),
                                        icon: const Icon(
                                          AppIcons.delete,
                                          size: 20,
                                          color: AppColors.criticalAction,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                      ],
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
