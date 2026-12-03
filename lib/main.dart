import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';
import 'package:app_contenedores/features/containers/presentation/pages/containers_page.dart';
import 'package:app_contenedores/features/settings/presentation/providers/settings_provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Permitir todas las orientaciones
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // ── Solicitar permisos de almacenamiento al arrancar ──
  if (Platform.isAndroid) {
    await _requestStoragePermissions();
  }

  final container = ProviderContainer();
  await container.read(settingsProvider.notifier).init();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MyApp(),
    ),
  );
}

Future<void> _requestStoragePermissions() async {
  try {
    final manageStatus = await Permission.manageExternalStorage.status;
    if (!manageStatus.isGranted) {
      await Permission.manageExternalStorage.request();
    }

    final storageStatus = await Permission.storage.status;
    if (!storageStatus.isGranted) {
      await Permission.storage.request();
    }
  } catch (e) {
    debugPrint('[Main] Error solicitando permisos: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ShadApp(
      title: 'Sistema de Evidencia de Embarques',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const ContainersPage(),
    );
  }
}
