import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';

class _AuthFrame extends StatelessWidget {
  final String title, subtitle;
  final Widget form;
  const _AuthFrame({required this.title, required this.subtitle, required this.form});

  @override
  Widget build(BuildContext context) {
    final panel = Container(
      color: AppColors.red,
      padding: const EdgeInsets.all(48),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.lunch_dining, color: AppColors.darkRed, size: 30),
        ),
        const SizedBox(height: 24),
        const Text('TiffinHub', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        const Text('Plans, menus, subscriptions and deliveries — managed in one place.',
            style: TextStyle(color: Colors.white, fontSize: 16, height: 1.5)),
      ]),
    );
    final formSide = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(subtitle, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 28),
            form,
          ]),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.white,
      body: isMobile(context)
          ? formSide
          : Row(children: [Expanded(flex: 5, child: panel), Expanded(flex: 6, child: formSide)]),
    );
  }
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _show = false, _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await ref.read(authProvider.notifier).login(_email.text.trim(), _pass.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final notice = ref.watch(authProvider.select((a) => a.notice));
    return _AuthFrame(
      title: 'Welcome back',
      subtitle: 'Sign in to your account to continue.',
      form: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (notice != null && _error == null) _Banner(notice, warning: true),
          if (_error != null) _Banner(_error!),
          CustomTextField(
            controller: _email,
            label: 'Email',
            keyboardType: TextInputType.emailAddress,
            validator: (v) => (v == null || !_emailRe.hasMatch(v.trim())) ? 'Enter a valid email address' : null,
          ),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _pass,
            label: 'Password',
            obscure: !_show,
            onSubmitted: (_) => _submit(),
            suffix: IconButton(icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20), onPressed: () => setState(() => _show = !_show)),
            validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
          ),
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, child: PrimaryButton('Sign in', busy: _busy, onPressed: _submit)),
          const SizedBox(height: 16),
          Row(children: [
            const Text("Don't have an account?", style: TextStyle(color: AppColors.muted)),
            TextButton(onPressed: () => context.go('/register'), child: const Text('Create one')),
          ]),
        ]),
      ),
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _show = false, _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await ref.read(authProvider.notifier).register(_name.text.trim(), _email.text.trim(), _pass.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        title: 'Create your account',
        subtitle: 'Join to browse plans and manage subscriptions.',
        form: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_error != null) _Banner(_error!),
            CustomTextField(
              controller: _name,
              label: 'Full name',
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : (v.trim().length > 120 ? 'Max 120 characters' : null),
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _email,
              label: 'Email',
              keyboardType: TextInputType.emailAddress,
              validator: (v) => (v == null || !_emailRe.hasMatch(v.trim())) ? 'Enter a valid email address' : null,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _pass,
              label: 'Password',
              hint: 'At least 6 characters',
              obscure: !_show,
              onSubmitted: (_) => _submit(),
              suffix: IconButton(icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20), onPressed: () => setState(() => _show = !_show)),
              validator: (v) => (v == null || v.length < 6) ? 'Minimum 6 characters' : null,
            ),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: PrimaryButton('Create account', busy: _busy, onPressed: _submit)),
            const SizedBox(height: 16),
            Row(children: [
              const Text('Already registered?', style: TextStyle(color: AppColors.muted)),
              TextButton(onPressed: () => context.go('/login'), child: const Text('Sign in')),
            ]),
          ]),
        ),
      );
}

class _Banner extends StatelessWidget {
  final String text;
  final bool warning;
  const _Banner(this.text, {this.warning = false});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: warning ? AppColors.lightYellow : const Color(0xFFFDECEC),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: warning ? AppColors.yellow : AppColors.red.withValues(alpha: 0.4)),
        ),
        child: Text(text, style: TextStyle(color: warning ? AppColors.text : AppColors.darkRed)),
      );
}
