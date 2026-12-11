import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../services/photo.dart';
import '../state/app_state.dart';
import 'compose_sheet.dart';
import 'list_screen.dart';
import 'quotes_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets/goofy.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  CameraController? _camera;
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  bool _cameraFailed = false;
  bool _shooting = false;
  int _celebrate = 0;
  bool _confetti = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().notifier.requestPermissions();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _camera?.dispose();
      _camera = null;
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      _startCamera();
      context.read<AppState>().refreshReminders();
    }
  }

  Future<void> _startCamera() async {
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
        if (_cameras.isEmpty) throw Exception('no camera');
        final back = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
        _cameraIndex = back >= 0 ? back : 0;
      }
      final c = CameraController(_cameras[_cameraIndex], ResolutionPreset.medium, enableAudio: false);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _camera = c;
        _cameraFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _cameraFailed = true);
    }
  }

  /// Switches between the back and front cameras.
  Future<void> _flip() async {
    if (_cameras.length < 2) return;
    final old = _camera;
    setState(() {
      _camera = null;
      _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    });
    await old?.dispose();
    await _startCamera();
  }

  Future<void> _shoot() async {
    final c = _camera;
    if (c == null || !c.value.isInitialized || _shooting) return;
    setState(() => _shooting = true);
    try {
      final file = await c.takePicture();
      final raw = await file.readAsBytes();
      final small = kIsWeb ? compressPhoto(raw) : await compute(compressPhoto, raw);
      await _compose(photo: small);
    } catch (_) {
      // Ignore a failed shot; the user can try again.
    } finally {
      if (mounted) setState(() => _shooting = false);
    }
  }

  Future<void> _compose({Uint8List? photo, bool voice = false}) async {
    final saved = await showComposeSheet(context, photo: photo, startVoice: voice);
    if (saved == true && mounted) {
      setState(() {
        _celebrate++;
        _confetti = true;
      });
    }
  }

  Widget _preview() {
    final c = _camera;
    if (c != null && c.value.isInitialized) {
      final size = c.value.previewSize;
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size?.height ?? 300,
          height: size?.width ?? 300,
          child: CameraPreview(c),
        ),
      );
    }
    return Container(
      color: const Color(0xFF2A2A30),
      alignment: Alignment.center,
      child: _cameraFailed
          ? const Icon(Icons.no_photography_outlined, color: Colors.white54, size: 40)
          : const CircularProgressIndicator(color: Colors.white54),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final quote = app.quoteFor(DateTime.now());
    final urgentCount = app.urgent.length;

    return Scaffold(
      body: Stack(children: [
        SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final side = (box.maxWidth - 80).clamp(200.0, 340.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 32),
                child: Column(children: [
                  Row(children: [
                    _SyncChip(signedIn: app.account.signedIn, syncing: app.syncing, s: s),
                    const Spacer(),
                    IconButton(
                      tooltip: s.t('settings'),
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                    ),
                    Badge(
                      isLabelVisible: urgentCount > 0,
                      label: Text('$urgentCount'),
                      child: IconButton.filledTonal(
                        tooltip: s.t('memos'),
                        icon: const Icon(Icons.format_list_bulleted),
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const ListScreen())),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Wobble(
                    trigger: _celebrate,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: SizedBox(
                        width: side,
                        height: side,
                        child: Stack(fit: StackFit.expand, children: [
                          _preview(),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white70, width: 2),
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                          if (_cameras.length > 1)
                            Positioned(
                              right: 20,
                              bottom: 20,
                              child: IconButton.filled(
                                tooltip: 'Flip camera',
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black54,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(44, 44),
                                ),
                                icon: const Icon(Icons.flip_camera_ios_outlined),
                                onPressed: _flip,
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(s.t('aimHint'), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  const SizedBox(height: 14),
                  Semantics(
                    button: true,
                    label: 'Photo',
                    child: GestureDetector(
                      onTap: _shoot,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: _shooting ? 60 : 68,
                        height: _shooting ? 60 : 68,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ink, width: 5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _RoundButton(
                    icon: Icons.mic_none,
                    dark: true,
                    label: s.t('listening'),
                    onTap: () => _compose(voice: true),
                  ),
                  const SizedBox(height: 12),
                  _RoundButton(
                    icon: Icons.text_fields,
                    label: s.t('whatWhen'),
                    onTap: () => _compose(),
                  ),
                  const SizedBox(height: 20),
                  if (quote != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const QuotesScreen())),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            color: AppColors.card, borderRadius: BorderRadius.circular(16)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.t('quoteTitle').toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF8A5A00))),
                          const SizedBox(height: 4),
                          Text(quote.text, style: const TextStyle(fontSize: 14, height: 1.4)),
                        ]),
                      ),
                    ),
                ]),
              ),
            );
          }),
        ),
        if (_confetti)
          Positioned.fill(child: ConfettiBurst(onDone: () => setState(() => _confetti = false))),
      ]),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final bool dark;
  final String label;
  final VoidCallback onTap;

  const _RoundButton({required this.icon, required this.label, required this.onTap, this.dark = false});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: dark ? AppColors.ink : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: dark ? BorderSide.none : const BorderSide(color: AppColors.ink, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(icon, color: dark ? Colors.white : AppColors.ink),
            ),
          ),
        ),
      );
}

class _SyncChip extends StatelessWidget {
  final bool signedIn;
  final bool syncing;
  final S s;

  const _SyncChip({required this.signedIn, required this.syncing, required this.s});

  @override
  Widget build(BuildContext context) {
    final text = signedIn ? s.t('saved') : s.t('local');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: signedIn ? AppColors.okBg : Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (syncing)
          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
        else
          Icon(signedIn ? Icons.cloud_done_outlined : Icons.phone_android,
              size: 14, color: signedIn ? AppColors.ok : AppColors.muted),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 12, color: signedIn ? AppColors.ok : AppColors.muted)),
      ]),
    );
  }
}
