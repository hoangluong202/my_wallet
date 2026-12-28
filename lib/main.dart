import 'package:flutter/material.dart';
import 'core/di/injector.dart';
import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Setup dependencies (including the local Drift database).
  await setupDependencies();

  runApp(const MyApp());
}
