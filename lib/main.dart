import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'store.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = SakuStore();
  final repo = SakuRepo(store);
  runApp(SakuApp(store: store, repo: repo));
}

class SakuApp extends StatelessWidget {
  final SakuStore store;
  final SakuRepo repo;

  const SakuApp({super.key, required this.store, required this.repo});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Saku',
      debugShowCheckedModeBanner: false,
      theme: sakuTheme(),
      darkTheme: sakuTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: context.colors.surface,
                systemNavigationBarContrastEnforced: false,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
              ),
          child: child!,
        );
      },
      home: SakuRoot(store: store, repo: repo),
    );
  }
}
