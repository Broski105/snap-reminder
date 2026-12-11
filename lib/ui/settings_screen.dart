import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'quotes_screen.dart';
import 'theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;

    void toast(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings')), backgroundColor: AppColors.ground),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.translate),
          title: Text(s.t('language')),
          trailing: SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'fr', label: Text('FR')), ButtonSegment(value: 'en', label: Text('EN'))],
            selected: {app.lang},
            onSelectionChanged: (v) => app.setLang(v.first),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.mic_none),
          title: Text(s.t('voiceLang')),
          trailing: SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'fr', label: Text('FR')), ButtonSegment(value: 'en', label: Text('EN'))],
            selected: {app.voiceLang},
            onSelectionChanged: (v) => app.setVoiceLang(v.first),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.format_quote),
          title: Text(s.t('quoteTitle')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuotesScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.wb_sunny_outlined),
          title: Text(s.t('quoteTime')),
          trailing: Text('${app.quoteHour.toString().padLeft(2, '0')}:00'),
          onTap: () async {
            final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: app.quoteHour, minute: 0));
            if (t != null) await app.setQuoteHour(t.hour);
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.account_circle_outlined),
          title: Text(s.t('account')),
          subtitle: Text(app.account.signedIn
              ? s.t('syncedAs', {'email': app.account.email ?? ''})
              : (app.account.ready ? s.t('notSignedIn') : s.t('noFirebase'))),
          trailing: app.account.signedIn
              ? TextButton(onPressed: app.signOut, child: Text(s.t('signOut')))
              : TextButton(
                  onPressed: app.account.ready
                      ? () async {
                          try {
                            await app.signIn();
                          } catch (_) {
                            toast(s.t('signInFailed'));
                          }
                        }
                      : null,
                  child: Text(s.t('signIn'))),
        ),
        if (app.account.signedIn)
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: Color(0xFFB02A14)),
            title: Text(s.t('deleteAccount'), style: const TextStyle(color: Color(0xFFB02A14))),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  content: Text(s.t('deleteConfirm')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('delete'))),
                  ],
                ),
              );
              if (ok == true) {
                try {
                  await app.deleteAccount();
                } catch (_) {
                  toast(s.t('signInFailed'));
                }
              }
            },
          ),
        const Divider(),
        AboutListTile(
          icon: const Icon(Icons.info_outline),
          applicationName: s.t('appName'),
          applicationVersion: '1.0.0',
          aboutBoxChildren: const [
            Text('https://broski105.github.io/snap-reminder/privacy.html'),
          ],
          child: Text(s.t('privacy')),
        ),
      ]),
    );
  }
}
