import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../models/shopping.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/core_providers.dart';
import '../../providers/push_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/shop_providers.dart';
import '../../services/firebase_service.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/form_helpers.dart';

const analyticsPrefKey = 'analytics_opt_in';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final token = ref.read(pushProvider)?.token;
    await ref.read(sessionProvider.notifier).logout(fcmToken: token);
    if (context.mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    final settings = ref.watch(storeSettingsProvider).value ?? StoreSettings.fallback;
    final stats = ref.watch(profileStatsProvider).value ?? const {};

    return Scaffold(
      appBar: const BrandHeader(),
      body: ListView(padding: const EdgeInsets.all(Gap.page), children: [
        if (user == null)
          SurfaceCard(
            color: AppColors.primaryContainer,
            borderColor: AppColors.primaryContainer,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Welcome to Roselah Finds', style: AppText.headlineSm.copyWith(color: AppColors.onPrimaryContainer)),
              const SizedBox(height: Gap.xs),
              Text('Sign in to check out, save favourites and track your orders.', style: AppText.bodyMd.copyWith(color: AppColors.onPrimaryContainer)),
              const SizedBox(height: Gap.lg),
              PrimaryButton(label: 'Sign In', onPressed: () => context.push('/login?from=%2Faccount')),
              const SizedBox(height: Gap.sm),
              SecondaryButton(label: 'Create Account', onPressed: () => context.push('/register?from=%2Faccount')),
            ]),
          )
        else ...[
          Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.secondaryContainer,
              child: Text(user.firstName.isEmpty ? '?' : user.firstName[0].toUpperCase(), style: AppText.headlineMd.copyWith(color: AppColors.onSecondaryContainer)),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.name, style: AppText.headlineSm),
                Text(user.email, style: AppText.bodySm),
              ]),
            ),
            IconButton(tooltip: 'Edit profile', icon: const Icon(Icons.edit_outlined), onPressed: () => context.push('/profile/edit')),
          ]),
          const SizedBox(height: Gap.lg),
          Row(children: [
            _Stat(label: 'Orders', value: stats['orders'], onTap: () => context.push('/orders')),
            const SizedBox(width: Gap.sm),
            _Stat(label: 'Wishlist', value: stats['wishlist'], onTap: () => context.go('/wishlist')),
            const SizedBox(width: Gap.sm),
            _Stat(label: 'Unread', value: stats['unread_notifications'], onTap: () => context.push('/notifications')),
          ]),
          const SizedBox(height: Gap.xl),
          _Group(children: [
            _Item(icon: Icons.receipt_long_outlined, label: 'My Orders', onTap: () => context.push('/orders')),
            _Item(icon: Icons.location_on_outlined, label: 'Delivery addresses', onTap: () => context.push('/addresses')),
            _Item(icon: Icons.notifications_none_rounded, label: 'Notifications', onTap: () => context.push('/notifications')),
            _Item(icon: Icons.lock_outline_rounded, label: 'Change password', onTap: () => context.push('/profile/password')),
          ]),
        ],
        const SizedBox(height: Gap.lg),
        _Group(children: [
          _Item(icon: Icons.category_outlined, label: 'All categories', onTap: () => context.push('/categories')),
          if (settings.whatsapp != null)
            _Item(icon: Icons.chat_outlined, label: 'Chat with us on WhatsApp', onTap: () => launchUrl(Uri.parse('https://wa.me/${settings.whatsapp!.replaceAll(RegExp(r'[^0-9]'), '')}'), mode: LaunchMode.externalApplication)),
          if (settings.phone != null) _Item(icon: Icons.call_outlined, label: 'Call ${settings.phone}', onTap: () => launchUrl(Uri(scheme: 'tel', path: settings.phone))),
          if (settings.email != null) _Item(icon: Icons.mail_outline_rounded, label: 'Email us', onTap: () => launchUrl(Uri(scheme: 'mailto', path: settings.email))),
          _Item(icon: Icons.info_outline_rounded, label: 'About Roselah Finds', onTap: () => context.push('/about')),
        ]),
        if (FirebaseBootstrap.available && Env.enableAnalytics) ...[
          const SizedBox(height: Gap.lg),
          const _AnalyticsToggle(),
        ],
        if (user != null) ...[
          const SizedBox(height: Gap.xl),
          SecondaryButton(label: 'Sign Out', icon: Icons.logout_rounded, onPressed: () => _signOut(context, ref)),
          const SizedBox(height: Gap.sm),
          TextButton(
            onPressed: () => showDialog<void>(context: context, builder: (_) => const _DeleteAccountDialog()),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete my account'),
          ),
        ],
        const SizedBox(height: Gap.xl),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.onTap});
  final String label;
  final Object? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: AppColors.surfaceLowest,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: const BorderSide(color: AppColors.outlineVariant)),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.lg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.md),
              child: Column(children: [
                Text('${value ?? '–'}', style: AppText.price(AppText.headlineMd)),
                Text(label, style: AppText.bodySm),
              ]),
            ),
          ),
        ),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const Divider(height: 1, indent: 56),
          ],
        ]),
      );
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(label, style: AppText.titleSm),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.onSurfaceVariant),
        onTap: onTap,
      );
}

/// Lets the customer opt in or out of anonymous usage analytics.
class _AnalyticsToggle extends ConsumerStatefulWidget {
  const _AnalyticsToggle();

  @override
  ConsumerState<_AnalyticsToggle> createState() => _AnalyticsToggleState();
}

class _AnalyticsToggleState extends ConsumerState<_AnalyticsToggle> {
  late bool _on = ref.read(sharedPreferencesProvider).getBool(analyticsPrefKey) ?? true;

  @override
  Widget build(BuildContext context) => SurfaceCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          title: Text('Share anonymous usage data', style: AppText.titleSm),
          subtitle: Text('Helps us improve the app. No payment or personal details are included.', style: AppText.bodySm),
          value: _on,
          onChanged: (v) async {
            setState(() => _on = v);
            await ref.read(sharedPreferencesProvider).setBool(analyticsPrefKey, v);
            await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(v);
          },
        ),
      );
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(profileServiceProvider).deleteAccount(_password.text);
      await ref.read(tokenStorageProvider).clear();
      ref.invalidate(sessionProvider);
      if (mounted) {
        Navigator.pop(context);
        context.go('/home');
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Your profile, addresses, cart and wishlist will be removed. Order records are kept for accounting as the law requires.'),
          const SizedBox(height: Gap.md),
          PasswordField(controller: _password, hint: 'Enter your password to confirm'),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: Gap.sm), child: Text(_error!, style: AppText.bodySm.copyWith(color: AppColors.error))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep account')),
          TextButton(
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(_busy ? 'Deleting…' : 'Delete'),
          ),
        ],
      );
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _server = ServerErrors();
  late final AppUser? _user = ref.read(sessionProvider).value;
  late final _name = TextEditingController(text: _user?.name);
  late final _email = TextEditingController(text: _user?.email);
  late final _phone = TextEditingController(text: _user?.phone);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await ref.read(profileServiceProvider).update(name: _name.text.trim(), email: _email.text.trim(), phone: _phone.text.trim());
      ref.read(sessionProvider.notifier).updateUser(user);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const DetailAppBar(title: 'Edit profile'),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
            FormErrorBanner(_error),
            LabeledField(
              label: 'Full name',
              child: TextFormField(controller: _name, textCapitalization: TextCapitalization.words, validator: (v) => _server['name'] ?? Validators.required(v, 'Your name')),
            ),
            LabeledField(
              label: 'Email',
              child: TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, validator: (v) => _server['email'] ?? Validators.email(v)),
            ),
            LabeledField(
              label: 'Phone (optional)',
              child: TextFormField(controller: _phone, keyboardType: TextInputType.phone, validator: (v) => _server['phone'] ?? Validators.phone(v, required: false)),
            ),
            PrimaryButton(label: 'Save Changes', onPressed: _save, loading: _busy),
          ]),
        ),
      );
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _server = ServerErrors();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(profileServiceProvider).changePassword(_current.text, _next.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed')));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const DetailAppBar(title: 'Change password'),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
            FormErrorBanner(_error),
            LabeledField(
              label: 'Current password',
              child: PasswordField(controller: _current, textInputAction: TextInputAction.next, validator: (v) => _server['current_password'] ?? Validators.required(v, 'Current password')),
            ),
            LabeledField(
              label: 'New password',
              child: PasswordField(
                controller: _next,
                hint: 'At least 8 characters',
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => _server['password'] ?? Validators.password(v),
              ),
            ),
            PrimaryButton(label: 'Update Password', onPressed: _save, loading: _busy),
          ]),
        ),
      );
}

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeSettingsProvider).value ?? StoreSettings.fallback;
    return Scaffold(
      appBar: const DetailAppBar(title: 'About'),
      body: ListView(padding: const EdgeInsets.all(Gap.xl), children: [
        const Center(child: BrandLogo(size: 88, radius: Radii.xl)),
        const SizedBox(height: Gap.lg),
        Text(s.storeName, style: AppText.headlineLg, textAlign: TextAlign.center),
        Text(s.slogan, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant), textAlign: TextAlign.center),
        const SizedBox(height: Gap.xl),
        if (s.about != null) ...[Text(s.about!, style: AppText.bodyMd), const SizedBox(height: Gap.xl)],
        SurfaceCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Contact', style: AppText.titleMd),
            const SizedBox(height: Gap.sm),
            if (s.address != null) Text(s.address!, style: AppText.bodyMd),
            if (s.phone != null) Text(s.phone!, style: AppText.bodyMd),
            if (s.email != null) Text(s.email!, style: AppText.bodyMd),
            if (s.address == null && s.phone == null && s.email == null) Text('Contact details coming soon.', style: AppText.bodySm),
          ]),
        ),
        const SizedBox(height: Gap.xl),
        SurfaceCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your privacy', style: AppText.titleMd),
            const SizedBox(height: Gap.sm),
            Text(
              'We use your name, phone, email and delivery address only to process and deliver your orders. '
              'Card details are entered on our payment provider\'s secure page and never stored by Roselah Finds. '
              'You can update your details or delete your account at any time from the Account tab.',
              style: AppText.bodyMd,
            ),
          ]),
        ),
      ]),
    );
  }
}
