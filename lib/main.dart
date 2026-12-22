import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'wa.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.i.init();
  await WhatsApp.setRoot(Store.i.root.path);
  runApp(const LaqtaApp());
}

class LaqtaApp extends StatelessWidget {
  const LaqtaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'لقطة',
      debugShowCheckedModeBanner: false,
      theme: T.theme(),
      locale: const Locale('ar'),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomeScreen(),
    );
  }
}
