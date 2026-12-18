import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../providers/core_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/form_helpers.dart';

/// Shared layout for the sign-in screens: logo, title, subtitle, then the form.
class _AuthLayout extends StatelessWidget {
  const _AuthLayout({required this.title, required this.subtitle, required this.children});

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.xl),
              children: [
                Row(children: [
                  CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
                    ),
                ]),
                const SizedBox(height: Gap.lg),
                const Center(child: BrandLogo(size: 72, radius: Radii.lg)),
                const SizedBox(height: Gap.lg),
                Semantics(header: true, child: Text(title, style: AppText.headlineLg, textAlign: TextAlign.center)),
                const SizedBox(height: Gap.xs),
                Text(subtitle, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant), textAlign: TextAlign.center),
                const SizedBox(height: Gap.xl),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchLink extends StatelessWidget {
  const _SwitchLink({required this.text, required this.action, required this.onTap});
  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Gap.lg),
        child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(text, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
          TextButton(onPressed: onTap, child: Text(action)),
        ]),
      );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.from});
  final String? from;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _server = ServerErrors();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).login(_email.text, _password.text);
      TextInput.finishAutofillContext();
      // The router redirect sends the customer back to where they came from.
      if (mounted) context.go(widget.from ?? '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to see your cart, wishlist and orders.',
      children: [
        FormErrorBanner(_error),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(children: [
              LabeledField(
                label: 'Email',
                child: TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(hintText: 'you@example.com', prefixIcon: Icon(Icons.mail_outline_rounded, size: 20)),
                  onChanged: (_) => _server.clear('email'),
                  validator: (v) => _server['email'] ?? Validators.email(v),
                ),
              ),
              LabeledField(
                label: 'Password',
                child: PasswordField(
                  controller: _password,
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) => _server.clear('password'),
                  validator: (v) => _server['password'] ?? Validators.required(v, 'Password'),
                ),
              ),
            ]),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => context.push('/forgot-password'), child: const Text('Forgot password?')),
        ),
        const SizedBox(height: Gap.md),
        PrimaryButton(label: 'Sign In', onPressed: _submit, loading: _busy),
        _SwitchLink(
          text: 'New to Roselah Finds?',
          action: 'Create account',
          onTap: () => context.pushReplacement(Uri(path: '/register', queryParameters: {'from': ?widget.from}).toString()),
        ),
        TextButton(onPressed: () => context.go('/home'), child: const Text('Continue browsing as a guest')),
      ],
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.from});
  final String? from;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _server = ServerErrors();
  String? _error;
  bool _busy = false;
  bool _agreed = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    if (!_agreed) {
      setState(() => _error = 'Please accept the terms and privacy policy to continue.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).register(name: _name.text, email: _email.text, phone: _phone.text, password: _password.text);
      TextInput.finishAutofillContext();
      if (mounted) context.go(widget.from ?? '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: 'Create your account',
      subtitle: 'Save favourites, check out faster and track your orders.',
      children: [
        FormErrorBanner(_error),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(children: [
              LabeledField(
                label: 'Full name',
                child: TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(hintText: 'e.g. Nakato Sarah', prefixIcon: Icon(Icons.person_outline_rounded, size: 20)),
                  validator: (v) => _server['name'] ?? Validators.required(v, 'Your name'),
                ),
              ),
              LabeledField(
                label: 'Email',
                child: TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(hintText: 'you@example.com', prefixIcon: Icon(Icons.mail_outline_rounded, size: 20)),
                  onChanged: (_) => _server.clear('email'),
                  validator: (v) => _server['email'] ?? Validators.email(v),
                ),
              ),
              LabeledField(
                label: 'Phone (optional)',
                child: TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(hintText: '0772 123456', prefixIcon: Icon(Icons.phone_outlined, size: 20)),
                  onChanged: (_) => _server.clear('phone'),
                  validator: (v) => _server['phone'] ?? Validators.phone(v, required: false),
                ),
              ),
              LabeledField(
                label: 'Password',
                child: PasswordField(
                  controller: _password,
                  hint: 'At least 8 characters',
                  autofillHints: const [AutofillHints.newPassword],
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) => _server.clear('password'),
                  validator: (v) => _server['password'] ?? Validators.password(v),
                ),
              ),
            ]),
          ),
        ),
        CheckboxListTile(
          value: _agreed,
          onChanged: (v) => setState(() => _agreed = v ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text('I agree to the terms of sale and privacy policy', style: AppText.bodyMd),
          subtitle: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft, minimumSize: const Size(0, 32)),
            onPressed: () => context.push('/about'),
            child: const Text('Read them'),
          ),
        ),
        const SizedBox(height: Gap.md),
        PrimaryButton(label: 'Create Account', onPressed: _submit, loading: _busy),
        _SwitchLink(
          text: 'Already have an account?',
          action: 'Sign in',
          onTap: () => context.pushReplacement(Uri(path: '/login', queryParameters: {'from': ?widget.from}).toString()),
        ),
      ],
    );
  }
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _server = ServerErrors();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref.read(authServiceProvider).forgotPassword(_email.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      context.pushReplacement(Uri(path: '/reset-password', queryParameters: {'email': _email.text.trim()}).toString());
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: 'Reset your password',
      subtitle: 'Enter your account email and we\'ll send you a 6-digit code.',
      children: [
        FormErrorBanner(_error),
        Form(
          key: _form,
          child: LabeledField(
            label: 'Email',
            child: TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(hintText: 'you@example.com', prefixIcon: Icon(Icons.mail_outline_rounded, size: 20)),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) => _server['email'] ?? Validators.email(v),
            ),
          ),
        ),
        PrimaryButton(label: 'Send Code', onPressed: _submit, loading: _busy),
        TextButton(
          onPressed: () => context.push(Uri(path: '/reset-password', queryParameters: {'email': _email.text.trim()}).toString()),
          child: const Text('I already have a code'),
        ),
      ],
    );
  }
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.email});
  final String email;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _server = ServerErrors();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref.read(authServiceProvider).resetPassword(email: _email.text, code: _code.text, password: _password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      context.go('/login');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: 'Choose a new password',
      subtitle: 'Enter the 6-digit code from your email. It expires after 60 minutes.',
      children: [
        FormErrorBanner(_error),
        Form(
          key: _form,
          child: Column(children: [
            LabeledField(
              label: 'Email',
              child: TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.mail_outline_rounded, size: 20)),
                validator: (v) => _server['email'] ?? Validators.email(v),
              ),
            ),
            LabeledField(
              label: 'Code',
              child: TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppText.price(AppText.titleLg.copyWith(letterSpacing: 6)),
                decoration: const InputDecoration(hintText: '000000', counterText: '', prefixIcon: Icon(Icons.pin_outlined, size: 20)),
                validator: (v) => _server['code'] ?? ((v ?? '').length == 6 ? null : 'Enter the 6-digit code'),
              ),
            ),
            LabeledField(
              label: 'New password',
              child: PasswordField(
                controller: _password,
                hint: 'At least 8 characters',
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _submit(),
                validator: (v) => _server['password'] ?? Validators.password(v),
              ),
            ),
          ]),
        ),
        PrimaryButton(label: 'Update Password', onPressed: _submit, loading: _busy),
      ],
    );
  }
}
