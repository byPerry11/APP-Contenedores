import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Canal de comunicación con el lado nativo (Kotlin) para operaciones
/// de almacenamiento usando SAF (Storage Access Framework).
///
/// SAF es la ÚNICA forma confiable de escribir a dispositivos USB/OTG
/// en Android 11+ (especialmente Samsung).
/// dart:io NO funciona para escritura en almacenamiento removible.
class SafChannel {
  static const _channel = MethodChannel('com.corzolabs.app_contenedores/saf');

  /// Abre el selector de directorios del sistema (SAF) para que el
  /// usuario elija una carpeta destino.
  ///
  /// Retorna un [SafDirectoryResult] con el URI y nombre del directorio,
  /// o null si el usuario canceló.
  ///
  /// Los permisos se toman como persistentes automáticamente.
  static Future<SafDirectoryResult?> pickDirectory() async {
    try {
      final result = await _channel.invokeMethod<Map>('pickDirectory');
      if (result == null) return null;

      return SafDirectoryResult(
        uri: result['uri'] as String,
        displayName: result['displayName'] as String,
      );
    } on PlatformException catch (e) {
      debugPrint('[SAF] Error en pickDirectory: ${e.message}');
      rethrow;
    }
  }

  /// Escribe un archivo en el árbol SAF seleccionado.
  ///
  /// [uri] es el URI del árbol SAF base (obtenido de pickDirectory).
  /// [relativePath] es la ruta relativa dentro del árbol,
  ///   ej: "INV-001/CONT-A/foto.jpg"
  /// [bytes] es el contenido del archivo.
  ///
  /// Los directorios intermedios se crean automáticamente.
  static Future<bool> writeFile({
    required String uri,
    required String relativePath,
    required Uint8List bytes,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('writeFile', {
        'uri': uri,
        'relativePath': relativePath,
        'bytes': bytes,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('[SAF] Error en writeFile ($relativePath): ${e.message}');
      rethrow;
    }
  }

  /// Obtiene el URI persistido guardado (si existe).
  ///
  /// Retorna un [SafDirectoryResult] si hay un URI guardado, o null.
  static Future<SafDirectoryResult?> getPersistedUri() async {
    try {
      final result = await _channel.invokeMethod<Map>('getPersistedUri');
      if (result == null) return null;

      return SafDirectoryResult(
        uri: result['uri'] as String,
        displayName: result['displayName'] as String,
      );
    } on PlatformException catch (e) {
      debugPrint('[SAF] Error en getPersistedUri: ${e.message}');
      return null;
    }
  }

  /// Limpia el URI persistido y libera los permisos.
  static Future<void> clearPersistedUri() async {
    try {
      await _channel.invokeMethod<bool>('clearPersistedUri');
    } on PlatformException catch (e) {
      debugPrint('[SAF] Error en clearPersistedUri: ${e.message}');
    }
  }

  /// Verifica si un URI persistido aún tiene acceso válido.
  static Future<bool> checkUriAccess(String uri) async {
    try {
      final result = await _channel.invokeMethod<bool>('checkUriAccess', {
        'uri': uri,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('[SAF] Error en checkUriAccess: ${e.message}');
      return false;
    }
  }
}

/// Resultado de la selección de directorio SAF.
class SafDirectoryResult {
  final String uri;
  final String displayName;

  SafDirectoryResult({
    required this.uri,
    required this.displayName,
  });

  @override
  String toString() => 'SAF: $displayName ($uri)';
}
