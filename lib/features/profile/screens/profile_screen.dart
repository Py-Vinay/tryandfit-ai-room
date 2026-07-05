import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/providers/credits_provider.dart';
import '../../../shared/services/firestore_service.dart';
import '../../../shared/widgets/app_bottom_nav.dart';

final _tryOnCountProvider =
    StreamProvider.family<int, String>((ref, uid) {
  return ref.read(firestoreServiceProvider).tryOnCountStream(uid);
});

final _savedLooksCountProvider =
    StreamProvider.family<int, String>((ref, uid) {
  return ref.read(firestoreServiceProvider).savedLooksCountStream(uid);
});

Future<void> _launchOrShowError(BuildContext context, Uri uri) async {
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open that link')),
    );
  }
}

/// `AppConfig.privacyPolicyUrl` points to a domain that isn't registered
/// yet, so linking out would show a broken-page error. Show an honest
/// placeholder instead of fabricated legal text until a real policy page
/// exists at that URL.
void _showPrivacyPolicyPlaceholder(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1C182A),
      title: const Text('Privacy policy'),
      content: const Text(
        'Our full privacy policy page is coming soon. In the meantime, if '
        'you have any questions about how your data is handled, reach out '
        'at ${AppConfig.supportEmail}.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final credits = ref.watch(creditsProvider);
    final user = ref.watch(authStateProvider).valueOrNull;

    final displayName = user?.displayName ?? 'Guest';
    final email = user?.email ?? '';
    final photoUrl = user?.photoURL;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'G';

    return Scaffold(
      bottomNavigationBar: const AppBottomNav(currentIndex: 3),
      body: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(photoUrl: photoUrl, initial: initial),
                  const SizedBox(height: AppSpacing.md),
                  Text(displayName,
                      style: Theme.of(context).textTheme.titleLarge),
                  if (email.isNotEmpty)
                    Text(email,
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Row(
                children: [
                  _StatColumn(
                    value: user == null
                        ? '0'
                        : ref
                            .watch(_tryOnCountProvider(user.uid))
                            .when(
                              data: (count) => '$count',
                              loading: () => '…',
                              error: (_, __) => '—',
                            ),
                    label: 'Try-ons',
                  ),
                  _StatColumn(value: '$credits', label: 'Credits'),
                  _StatColumn(
                    value: user == null
                        ? '0'
                        : ref
                            .watch(_savedLooksCountProvider(user.uid))
                            .when(
                              data: (count) => '$count',
                              loading: () => '…',
                              error: (_, __) => '—',
                            ),
                    label: 'Saved',
                  ),
                ],
              ),
            ),
            const Divider(),
            _MenuRow(
              icon: Icons.favorite_outline,
              label: 'Saved looks',
              onTap: () => context.go(AppRoutes.savedLooks),
            ),
            _MenuRow(
              icon: Icons.history,
              label: 'Try-on history',
              onTap: () => context.go(AppRoutes.history),
            ),
            _MenuRow(
              icon: Icons.bolt_outlined,
              label: 'Buy credits',
              onTap: () => context.go(AppRoutes.credits),
            ),
            _MenuRow(
              icon: Icons.receipt_long_outlined,
              label: 'Purchase history',
              onTap: () => context.go(AppRoutes.purchaseHistory),
            ),
            _MenuRow(
              icon: Icons.settings_outlined,
              label: 'Settings',
              onTap: () {},
            ),
            _MenuRow(
              icon: Icons.help_outline,
              label: 'Help & support',
              onTap: () => _launchOrShowError(
                  context, Uri(scheme: 'mailto', path: AppConfig.supportEmail)),
            ),
            _MenuRow(
              icon: Icons.shield_outlined,
              label: 'Privacy policy',
              onTap: () => _showPrivacyPolicyPlaceholder(context),
            ),
            if (email == AppConfig.developerEmail)
              _MenuRow(
                icon: Icons.code,
                label: 'Developer',
                onTap: () => context.push(AppRoutes.developer),
              ),
            _MenuRow(
              icon: Icons.logout,
              label: 'Sign out',
              isDestructive: true,
              onTap: () {
                ref.read(authServiceProvider).signOut().then((_) {
                  if (context.mounted) context.go(AppRoutes.splash);
                });
              },
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoUrl, required this.initial});

  final String? photoUrl;
  final String initial;

  @override
  Widget build(BuildContext context) {
    if (photoUrl != null) {
      return CircleAvatar(
        radius: 32,
        backgroundImage: NetworkImage(photoUrl!),
        backgroundColor: AppColors.accent,
      );
    }
    return Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.accent, AppColors.accentLight],
        ),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
            fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: AppColors.accentLavender),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppColors.error : AppColors.textPrimary;
    return ListTile(
      onTap: onTap,
      leading: Icon(
        icon,
        color: isDestructive ? AppColors.error : AppColors.accentLavender,
        size: 22,
      ),
      title: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w500),
      ),
      trailing: const Icon(Icons.chevron_right,
          color: AppColors.textTertiary, size: 18),
    );
  }
}
