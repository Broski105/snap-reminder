import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/quotes.dart';
import '../state/app_state.dart';
import 'home_screen.dart';
import 'theme.dart';

class QuotesScreen extends StatefulWidget {
  final bool onboarding;
  const QuotesScreen({super.key, this.onboarding = false});

  @override
  State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  String? _busy;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    if (app.account.signedIn) {
      app.quotes.refreshCatalog().then((_) {
        if (mounted) setState(() {});
      }).catchError((_) {});
    }
  }

  Future<void> _pick(AppState app, QuoteCategory c) async {
    final s = app.s;
    if (app.quotes.isAvailable(c.id)) {
      await app.setQuoteCategory(c.id, mix: false);
      return;
    }
    if (!app.account.signedIn) {
      _toast(s.t('needAccount'));
      return;
    }
    setState(() => _busy = c.id);
    try {
      await app.quotes.download(c.id);
      await app.setQuoteCategory(c.id, mix: false);
    } catch (_) {
      _toast(s.t('needNetwork'));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _toast(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _done(AppState app) async {
    if (widget.onboarding) {
      await app.finishOnboarding();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()), (_) => false);
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _tile(AppState app, QuoteCategory c) {
    final selected = !app.quoteMix && app.quoteCategory == c.id;
    final locked = !app.quotes.isAvailable(c.id) && !app.account.signedIn;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _pick(app, c),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppColors.ink : AppColors.line, width: 1.5),
        ),
        child: Row(children: [
          Expanded(
            child: Text(c.name(app.lang),
                style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
          ),
          if (_busy == c.id)
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
          else if (locked)
            const Icon(Icons.lock_outline, size: 16),
        ]),
      ),
    );
  }

  Widget _grid(AppState app, List<QuoteCategory> cats) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 3.4,
        children: [for (final c in cats) _tile(app, c)],
      );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final today = app.quoteFor(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(s.t('quoteTitle')), backgroundColor: AppColors.ground),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(s.t('quoteExplain'), style: const TextStyle(color: AppColors.muted, height: 1.45)),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(s.t('oneCategory'))),
              ButtonSegment(value: true, label: Text(s.t('mixAll'))),
            ],
            selected: {app.quoteMix},
            onSelectionChanged: (v) => app.setQuoteCategory(app.quoteCategory, mix: v.first),
          ),
          const SizedBox(height: 16),
          Text(s.t('offlineCats'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
          const SizedBox(height: 8),
          _grid(app, QuoteService.builtIn),
          if (app.quotes.online.isNotEmpty || !app.account.signedIn) ...[
            const SizedBox(height: 16),
            Text(s.t('onlineCats'),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
            const SizedBox(height: 8),
            if (app.quotes.online.isEmpty)
              Text(s.t('needAccount'), style: const TextStyle(color: AppColors.muted))
            else
              _grid(app, app.quotes.online),
          ],
          if (today != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16)),
              child: Text(today.text, style: const TextStyle(fontSize: 15, height: 1.4)),
            ),
          ],
          const SizedBox(height: 20),
          OutlinedButton(onPressed: () => _done(app), child: Text(s.t('done'))),
        ],
      ),
    );
  }
}
