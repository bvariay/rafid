import 'dart:ffi';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqlite3/open.dart';

import 'app_state.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    // winsqlite3.dll ships with Windows 10/11, so no extra DLL has to be bundled.
    open.overrideFor(OperatingSystem.windows, () => DynamicLibrary.open('winsqlite3.dll'));
  } else if (Platform.isLinux) {
    // Works without the -dev package: only the runtime library libsqlite3-0 is needed.
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  }
  await AppState.load();
  runApp(const SaedPosApp());
}

class SaedPosApp extends StatelessWidget {
  const SaedPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppState.storeName,
      builder: (context, name, _) => MaterialApp(
        title: name,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: const Color(0xFF0F766E),
          visualDensity: VisualDensity.comfortable,
        ),
        home: const Shell(),
      ),
    );
  }
}
