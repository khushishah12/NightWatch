import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/validators.dart';
import 'package:nightwatch/features/shared/widgets/nw_brand_mark.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_text_field.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/auth_state.dart';
import 'package:nightwatch/providers/auth_provider.dart';

/// Login screen matching Stitch `login/code.html`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _rememberMe = true;
  bool _showResetNote = false;

  @override
  void initState() {
    super.initState();
    _rememberMe = ref.read(authProvider).rememberMe;
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final success = await ref
        .read(authProvider.notifier)
        .signIn(
          phoneNumber: _phoneController.text,
          password: _passwordController.text,
          rememberMe: _rememberMe,
        );
    if (!mounted || !success) return;
    context.go(RoutePaths.roleSelection);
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
                    onBack: () => context.go(RoutePaths.onboarding),
                    center: const NwBrandMark(
                      size: 28,
                      iconSize: 16,
                      borderRadius: AppRadii.sm,
                      showTitle: true,
                      horizontal: true,
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          'Welcome back',
                          style: AppTypography.headlineLg.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Sign in with your phone number to check in or stay connected with your family.',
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
                                  label: 'Phone number',
                                  controller: _phoneController,
                                  hintText: '(555) 234-5678',
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  validator: Validators.phoneNumber,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                NwTextField(
                                  label: 'Password',
                                  controller: _passwordController,
                                  hintText: 'Enter your password',
                                  isPassword: true,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  validator: Validators.password,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        setState(
                                          () => _rememberMe = !_rememberMe,
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.sm,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Checkbox(
                                            value: _rememberMe,
                                            onChanged: (value) {
                                              setState(
                                                () =>
                                                    _rememberMe = value ?? true,
                                              );
                                            },
                                          ),
                                          Text(
                                            'Remember me',
                                            style: AppTypography.bodySm
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        setState(() => _showResetNote = true);
                                      },
                                      child: Text(
                                        'Forgot password?',
                                        style: AppTypography.labelMd.copyWith(
                                          color: AppColors.secondaryAction,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_showResetNote) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: AppSpacing.sm,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.md,
                                      ),
                                    ),
                                    child: Text(
                                      'We\'ll send a verification code to your phone number to reset your password.',
                                      style: AppTypography.bodySm.copyWith(
                                        color: AppColors.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                                if (authState.errorMessage != null) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: AppSpacing.sm,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.criticalContainer,
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.md,
                                      ),
                                    ),
                                    child: Text(
                                      authState.errorMessage!,
                                      style: AppTypography.bodySm.copyWith(
                                        color: AppColors.onCriticalContainer,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.md),
                                NwButton(
                                  label: 'Log In',
                                  isLoading: isLoading,
                                  onPressed: _submit,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'New to NightWatch?',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go(RoutePaths.register),
                        child: Text(
                          'Create an account',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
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
