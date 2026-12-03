import 'dart:io';
import 'package:flutter/foundation.dart';

/// Utilidad para detectar volúmenes de almacenamiento externo en Android.
///
/// En Android, los discos USB se montan típicamente en:
/// - /storage/XXXX-XXXX/ (USB drive)
/// - /storage/emulated/0/ (almacenamiento interno)
/// - /mnt/media_rw/XXXX-XXXX/ (algunos dispositivos Samsung)
///
/// Esta clase detecta los volúmenes disponibles y verifica
/// si son escribibles con dart:io (requiere MANAGE_EXTERNAL_STORAGE).
class StorageVolumeDetector {
  /// Rutas conocidas donde Android monta volúmenes externos.
  static const List<String> _storageMountPoints = [
    '/storage',
    '/mnt/media_rw',
  ];

  /// Detecta todos los volúmenes de almacenamiento disponibles.
  /// Retorna una lista de [StorageVolume] con información de cada uno.
  static Future<List<StorageVolume>> getAvailableVolumes() async {
    final volumes = <StorageVolume>[];

    if (!Platform.isAndroid) {
      // En Windows/desktop, no detectamos volúmenes USB automáticamente
      return volumes;
    }

    debugPrint('┌─────────────────────────────────────────────┐');
    debugPrint('│  DETECTANDO VOLÚMENES DE ALMACENAMIENTO     │');
    debugPrint('└─────────────────────────────────────────────┘');

    for (final mountPoint in _storageMountPoints) {
      try {
        final baseDir = Directory(mountPoint);
        if (!await baseDir.exists()) {
          debugPrint('[Volúmenes] $mountPoint no existe, saltando...');
          continue;
        }

        debugPrint('[Volúmenes] Escaneando: $mountPoint');

        await for (final entity in baseDir.list(followLinks: true)) {
          if (entity is Directory) {
            final name = entity.path.split('/').last;

            // Ignorar directorios del sistema
            if (name == 'self' || name == '.' || name == '..') continue;

            debugPrint('[Volúmenes] Encontrado: ${entity.path} ($name)');

            final isInternal = name == 'emulated';

            if (isInternal) {
              // Almacenamiento interno: /storage/emulated/0
              final internalPath = '${entity.path}/0';
              final internalDir = Directory(internalPath);
              if (await internalDir.exists()) {
                final writable = await _isWritable(internalPath);
                debugPrint('[Volúmenes]   → Interno: $internalPath [${writable ? "RW" : "RO"}]');
                volumes.add(StorageVolume(
                  path: internalPath,
                  label: 'Almacenamiento Interno',
                  isRemovable: false,
                  isWritable: writable,
                ));
              }
            } else {
              // Volumen externo (USB/SD): /storage/XXXX-XXXX
              final writable = await _isWritable(entity.path);
              debugPrint('[Volúmenes]   → Externo: ${entity.path} [${writable ? "RW" : "RO"}]');
              volumes.add(StorageVolume(
                path: entity.path,
                label: 'Disco Externo ($name)',
                isRemovable: true,
                isWritable: writable,
              ));
            }
          }
        }
      } catch (e) {
        debugPrint('[Volúmenes] Error escaneando $mountPoint: $e');
      }
    }

    // Log resumen
    debugPrint('[Volúmenes] ════════════════════════════════════════');
    debugPrint('[Volúmenes] Total detectados: ${volumes.length}');
    for (final v in volumes) {
      debugPrint('[Volúmenes]   ${v.isRemovable ? "🔌" : "📱"} ${v.label} '
          '→ ${v.path} [${v.isWritable ? "✅ Escribible" : "🔒 Solo lectura"}]');
    }
    debugPrint('[Volúmenes] ════════════════════════════════════════');

    return volumes;
  }

  /// Verifica si una ruta es escribible intentando crear un archivo temporal.
  static Future<bool> _isWritable(String path) async {
    try {
      final testFile = File('$path/.write_test_${DateTime.now().millisecondsSinceEpoch}');
      await testFile.writeAsString('test');
      await testFile.delete();
      return true;
    } catch (e) {
      debugPrint('[Volúmenes]   ⚠️ No escribible en $path: $e');
      return false;
    }
  }

  /// Obtiene solo los volúmenes externos (USB/SD) que están montados.
  static Future<List<StorageVolume>> getExternalVolumes() async {
    final volumes = await getAvailableVolumes();
    return volumes.where((v) => v.isRemovable).toList();
  }
}

/// Representa un volumen de almacenamiento detectado.
class StorageVolume {
  final String path;
  final String label;
  final bool isRemovable;
  final bool isWritable;

  StorageVolume({
    required this.path,
    required this.label,
    required this.isRemovable,
    required this.isWritable,
  });

  @override
  String toString() => '$label ($path) [${isWritable ? "RW" : "RO"}]';
}
