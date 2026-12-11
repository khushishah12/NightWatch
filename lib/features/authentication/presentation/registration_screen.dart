import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/validators.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_text_field.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/auth_state.dart';
import 'package:nightwatch/providers/auth_provider.dart';

/// Registration screen matching Stitch `registration/code.html`.
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _acceptedTerms = false;
  String? _termsError;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!_acceptedTerms) {
      setState(() {
        _termsError = 'Please agree to the Terms of Service and Privacy Policy.';
      });
    } else {
      setState(() => _termsError = null);
    }

    if (!formValid || !_acceptedTerms) return;

    final success = await ref
        .read(authProvider.notifier)
        .register(
          fullName: _nameController.text,
          phoneNumber: _phoneController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (!mounted || !success) return;
    context.go(RoutePaths.permissions);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isLoading = authState.status == AuthStatus.loading;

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
                    0,
                  ),
                  child: NwTopBar(
                    onBack: () => context.go(RoutePaths.login),
                    title: 'Create Account',
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Join NightWatch',
                          style: AppTypography.headlineMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Set up your account to get started in just a few steps.',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                NwTextField(
                                  label: 'Full name',
                                  controller: _nameController,
                                  hintText: 'Ramesh Kulkarni',
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.name],
                                  validator: (v) => Validators.requiredField(
                                    v,
                                    label: 'Full name',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Phone number',
                                  controller: _phoneController,
                                  hintText: '+91 98765 43210',
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  validator: Validators.phoneNumber,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Email address',
                                  controller: _emailController,
                                  hintText: 'ramesh.kulkarni@email.com',
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.email],
                                  validator: Validators.email,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Password',
                                  controller: _passwordController,
                                  hintText: 'Create a password',
                                  isPassword: true,
                                  textInputAction: TextInputAction.next,
                                  validator: Validators.password,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Confirm password',
                                  controller: _confirmController,
                                  hintText: 'Re-enter your password',
                                  isPassword: true,
                                  textInputAction: TextInputAction.done,
                                  validator: (v) => Validators.confirmPassword(
                                    v,
                                    _passwordController.text,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _acceptedTerms = !_acceptedTerms;
                                      if (_acceptedTerms) _termsError = null;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.sm,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.xs,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Checkbox(
                                          value: _acceptedTerms,
                                          onChanged: (value) {
                                            setState(() {
                                              _acceptedTerms = value ?? false;
                                              if (_acceptedTerms) {
                                                _termsError = null;
                                              }
                                            });
                                          },
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              top: 10,
                                            ),
                                            child: Text(
                                              'I agree to the NightWatch Terms of Service and Privacy Policy.',
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_termsError != null) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    _termsError!,
                                    style: AppTypography.bodySm.copyWith(
                                      color: AppColors.criticalAction,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.md),
                                NwButton(
                                  label: 'Create Account',
                                  isLoading: isLoading,
                                  onPressed: _submit,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Already have an account?',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            TextButton(
                              onPressed: () => context.go(RoutePaths.login),
                              child: Text(
                                'Log in',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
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
