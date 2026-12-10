import 'package:flutter/material.dart';

import 'screens/auth_gate.dart';
import 'widgets/app_lock_gate.dart';

class MoneyManagerApp extends StatelessWidget {
  const MoneyManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Money Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ),
      ),
      // The passcode lock sits above the Navigator so it also covers every
      // pushed screen and dialog.
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
      home: const AuthGate(),
    );
  }
}
