import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/snack_bar_extensions.dart';
import '../providers/auth_providers.dart';

/// Shown instead of the app whenever a signed-in user's email isn't
/// verified yet (see app_router.dart's redirect) — signup already sent
/// the link, so this is "check your inbox" plus resend/refresh actions,
/// not a form. Firebase doesn't push emailVerified changes automatically
/// when the link is clicked elsewhere, so "I've verified" explicitly
/// reloads the user and re-triggers the router's redirect.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _checking = false;
  bool _resending = false;

  Future<void> _checkVerified() async {
    setState(() => _checking = true);
    final user = await ref.read(authRepositoryProvider).reloadUser();
    // Forces authStateProvider's stream to resubscribe, which re-emits
    // the (now-reloaded) current user — that's what lets the router's
    // redirect notice emailVerified flipped to true. This happens
    // asynchronously though, so the "still unverified?" check just below
    // uses reloadUser's own return value directly instead of racing the
    // stream's resubscription (reading authStateProvider again right
    // here would still see the stale pre-reload value most of the time).
    ref.invalidate(authStateProvider);
    if (!mounted) return;
    setState(() => _checking = false);
    if (user?.emailVerified == false) {
      context.showSnack('Not verified yet — check your inbox (and spam folder).');
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    final result = await ref.read(authRepositoryProvider).resendVerificationEmail();
    if (!mounted) return;
    setState(() => _resending = false);
    result.when(
      ok: (_) => context.showSnack(
        "Verification email sent — check spam/junk if it doesn't show up.",
      ),
      err: (failure) => context.showSnack(failure.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authStateProvider).valueOrNull?.email;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify your email'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mark_email_unread_outlined, size: 56),
                  const SizedBox(height: 16),
                  Text(
                    'We sent a verification link to'
                    '${email != null ? '\n$email' : ' your email'}.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the link, then come back and continue below. '
                    "Don't see it? Check your spam/junk folder.",
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: _checking ? null : _checkVerified,
                    child: _checking
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('I\'ve verified — continue'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _resending ? null : _resend,
                    child: Text(_resending ? 'Sending…' : 'Resend email'),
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
