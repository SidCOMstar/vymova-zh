import 'package:material_ui/material_ui.dart';

import 'src/audio.dart';
import 'src/hanzi_text.dart';
import 'src/home.dart';
import 'src/progress.dart';
import 'src/themes.dart';
import 'src/edition.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final audio = AudioService();
  await audio.init();
  final progress = await Progress.load();
  audio.pronunciation.progress = progress;
  themeNotifier.value = activeTheme(progress);
  audio.mic = progress.mic;
  lookNotifier.value = activeLook(progress);
  hanziStyle.value = HanziStyle.of(progress);
  runApp(RepeatApp(audio: audio, progress: progress));
}

class RepeatApp extends StatefulWidget {
  const RepeatApp({super.key, required this.audio, required this.progress});

  final AudioService audio;
  final Progress progress;

  @override
  State<RepeatApp> createState() => _RepeatAppState();
}

class _RepeatAppState extends State<RepeatApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Голосові записи не переживають закриття застосунку.
    _lifecycle = AppLifecycleListener(onDetach: widget.audio.clearAll);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Колір і значок залежать від рівня: змінюються без перезапуску.
    return ValueListenableBuilder<LevelTheme>(
      valueListenable: themeNotifier,
      builder: (context, t, home) => ValueListenableBuilder<ThemeMode>(
        valueListenable: lookNotifier,
        builder: (context, look, _) => MaterialApp(
          title: appName,
          theme: buildTheme(t),
          darkTheme: buildTheme(t, Brightness.dark),
          themeMode: look,
          home: home,
        ),
      ),
      child: HomeScreen(audio: widget.audio, progress: widget.progress),
    );
  }
}
