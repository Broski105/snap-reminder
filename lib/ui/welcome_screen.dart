import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'quotes_screen.dart';
import 'theme.dart';
import 'widgets/goofy.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  Future<void> _signIn(BuildContext context, AppState app) async {
    final s = app.s;
    if (!app.account.ready) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('noFirebase'))));
      return;
    }
    try {
      await app.signIn();
      if (context.mounted) _next(context);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('signInFailed'))));
      }
    }
  }

  void _next(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuotesScreen(onboarding: true)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    Widget benefit(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(icon, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
          ]),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final l in const ['fr', 'en'])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(l == 'fr' ? 'Français' : 'English'),
                    selected: app.lang == l,
                    onSelected: (_) => app.setLang(l),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            const Center(child: Wobble(trigger: 1, child: Mascot(size: 120))),
            const SizedBox(height: 16),
            Text(s.t('welcomeTitle'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1.1)),
            const SizedBox(height: 10),
            Text(s.t('welcomeBody'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: AppColors.muted, height: 1.5)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('withAccount'), style: const TextStyle(fontWeight: FontWeight.w600)),
                benefit(Icons.cloud_outlined, s.t('benefitBackup')),
                benefit(Icons.smartphone, s.t('benefitPhone')),
                benefit(Icons.bookmark_outline, s.t('benefitQuotes')),
              ]),
            ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: AppColors.ink),
              onPressed: () => _signIn(context, app),
              child: Text(s.t('signIn')),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => _next(context), child: Text(s.t('continueOffline'))),
            const SizedBox(height: 10),
            Text(s.t('offlineNote'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.45)),
          ],
        ),
      ),
    );
  }
}
