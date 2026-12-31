import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme.dart';
import 'view/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: surface,
    ),
  );
  runApp(const ProviderScope(child: FreshKeep()));
}

class FreshKeep extends StatelessWidget {
  const FreshKeep({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FreshKeep',
    debugShowCheckedModeBanner: false,
    theme: freshTheme,
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const Dashboard(),
  );
}
