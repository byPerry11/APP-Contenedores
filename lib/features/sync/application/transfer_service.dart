import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:app_contenedores/core/services/saf_channel.dart';
import 'package:app_contenedores/core/services/storage_mutex.dart';
import 'package:app_contenedores/features/containers/data/database_helper.dart';
import 'package:app_contenedores/features/sync/domain/models/transfer_log_model.dart';

/// Resultado de una operación de transferencia a almacenamiento externo.
class TransferResult {
  final int totalTransferred;
  final int totalFailed;
  final String destinationPath;
  final DateTime timestamp;
  final String? errorDetail;

  TransferResult({
    required this.totalTransferred,
    required this.totalFailed,
    required this.destinationPath,
    required this.timestamp,
    this.errorDetail,
  });
}

/// Servicio responsable de copiar evidencias locales a un destino externo,
/// manteniendo la estructura de carpetas Invoice/Container/ y registrando
/// cada traspaso en la base de datos.
///
/// Soporta dos modos de escritura:
/// - **SAF** (Storage Access Framework): Para dispositivos USB/OTG en Android 11+.
///   Usa el MethodChannel nativo para escribir a través del ContentResolver.
/// - **dart:io**: Para almacenamiento interno o directorios con acceso directo.
class TransferService {
  final DatabaseHelper _db = DatabaseHelper();

  /// Transfiere todas las evidencias no sincronizadas usando SAF.
  ///
  /// [safUri] es el URI del árbol SAF obtenido del picker nativo.
  /// Estructura de destino: `safUri/InvoiceNumber/ContainerID/foto.png`
  ///
  /// Este método es el correcto para USB/OTG en Android 11+.
  Future<TransferResult> transferViaSaf({
    required String safUri,
    required String deviceId,
    required String displayName,
    required Function(int current, int total, String fileName) onProgress,
  }) async {
    return storageMutex.execute(() async {
      int transferred = 0;
      int failed = 0;
      String? lastError;

      try {
        // Verificar que el URI SAF sigue siendo accesible
        final hasAccess = await SafChannel.checkUriAccess(safUri);
        if (!hasAccess) {
          return TransferResult(
            totalTransferred: 0,
            totalFailed: 0,
            destinationPath: displayName,
            timestamp: DateTime.now(),
            errorDetail:
                'El destino "$displayName" ya no es accesible. '
                'Reconecta el dispositivo y selecciona la carpeta nuevamente.',
          );
        }

        final pendingRows = await _db.queryPendingEvidenceWithInfo();
        final total = pendingRows.length;

        debugPrint('[TransferSAF] Pending evidences: $total');
        for (final r in pendingRows) {
          try {
            debugPrint(
              '[TransferSAF] Pending item id=${r['id']} file=${r['file_path']} invoice=${r['invoice_number']} container=${r['container_id']}',
            );
          } catch (_) {}
        }

        if (total == 0) {
          return TransferResult(
            totalTransferred: 0,
            totalFailed: 0,
            destinationPath: displayName,
            timestamp: DateTime.now(),
          );
        }

        debugPrint(
          '[TransferSAF] Iniciando transferencia de $total archivos...',
        );

        for (int i = 0; i < pendingRows.length; i++) {
          final row = pendingRows[i];
          try {
            final filePath = row['file_path'] as String;
            final containerId =
                row['container_id'] as String? ?? 'SIN-CONTAINER';
            final invoiceNumber =
                row['invoice_number'] as String? ?? 'SIN-INVOICE';
            final evidenceId = row['id'] as String;

            final localFile = File(filePath);
            final rowIndex = row['row_index'] ?? 1;
            debugPrint(
              '[TransferSAF] Procesando evidenceId=$evidenceId file=$filePath invoice=$invoiceNumber container=$containerId rowIndex=$rowIndex',
            );

            if (!await localFile.exists()) {
              debugPrint(
                '[TransferSAF] Archivo no existe en disco, marcando como sincronizado para limpieza: $filePath (evidenceId=$evidenceId)',
              );
              await _db.updateEvidenceSyncStatus(evidenceId, true);
              failed++;
              continue;
            }

            // Leer los bytes del archivo local
            final bytes = await localFile.readAsBytes();
            final fileName = p.basename(filePath);

            // Construir ruta relativa: ContainerID/InvoiceNumber/fila_$row/fileName
            final relativePath =
                '$containerId/$invoiceNumber/fila_$rowIndex/$fileName';

            debugPrint(
              '[TransferSAF] Escribiendo (${i + 1}/$total): $relativePath',
            );

            // Escribir a través de SAF (MethodChannel → Kotlin → ContentResolver)
            bool success = false;
            try {
              success = await SafChannel.writeFile(
                uri: safUri,
                relativePath: relativePath,
                bytes: bytes,
              );
            } on PlatformException catch (pe) {
              debugPrint(
                '[TransferSAF] PlatformException escribiendo $relativePath: ${pe.message}',
              );
              lastError = pe.message;
              failed++;
              continue;
            } catch (e, st) {
              debugPrint(
                '[TransferSAF] Error escribiendo $relativePath: $e\n$st',
              );
              lastError = e.toString();
              failed++;
              continue;
            }

            if (!success) {
              failed++;
              lastError = 'No se pudo escribir: $fileName';
              debugPrint(
                '[TransferSAF] writeFile returned false for $relativePath',
              );
              continue;
            }

            // Reportar progreso
            onProgress(i + 1, total, fileName);

            // Marcar como sincronizado en BD
            await _db.updateEvidenceSyncStatus(evidenceId, true);

            transferred++;
          } catch (e, st) {
            debugPrint('[TransferSAF] Error en archivo: $e\n$st');
            lastError = e.toString();
            failed++;
          }
        }

        // Registrar el traspaso en la tabla de logs
        if (transferred > 0) {
          final log = TransferLogModel(
            id: const Uuid().v4(),
            destinationPath: '$displayName (SAF: $safUri)',
            fileCount: transferred,
            transferType: 'external_saf',
            timestamp: DateTime.now(),
            deviceId: deviceId,
          );
          await _db.insertTransferLog(log.toMap());
        }

        debugPrint(
          '[TransferSAF] ✅ Completado: $transferred OK, $failed errores',
        );

        return TransferResult(
          totalTransferred: transferred,
          totalFailed: failed,
          destinationPath: displayName,
          timestamp: DateTime.now(),
          errorDetail: failed > 0 ? lastError : null,
        );
      } catch (e) {
        debugPrint('[TransferSAF] Error general: $e');
        return TransferResult(
          totalTransferred: transferred,
          totalFailed: failed + 1,
          destinationPath: displayName,
          timestamp: DateTime.now(),
          errorDetail: e.toString(),
        );
      }
    });
  }

  /// Transfiere usando dart:io (solo para directorios internos accesibles).
  ///
  /// Este método funciona para almacenamiento interno pero NO para USB en
  /// Android 11+. Para USB, usar [transferViaSaf].
  Future<TransferResult> transferToExternal({
    required String targetPath,
    required String deviceId,
    required Function(int current, int total, String fileName) onProgress,
  }) async {
    return storageMutex.execute(() async {
      int transferred = 0;
      int failed = 0;
      String? lastError;

      try {
        // Verificar que el directorio destino es accesible
        final destRoot = Directory(targetPath);
        if (!await destRoot.exists()) {
          return TransferResult(
            totalTransferred: 0,
            totalFailed: 0,
            destinationPath: targetPath,
            timestamp: DateTime.now(),
            errorDetail:
                'El directorio de destino no existe o no es accesible: $targetPath',
          );
        }

        // Verificar permisos de escritura creando un archivo temporal
        try {
          final testFile = File(p.join(targetPath, '.transfer_test'));
          await testFile.writeAsString('test');
          await testFile.delete();
        } catch (e) {
          return TransferResult(
            totalTransferred: 0,
            totalFailed: 0,
            destinationPath: targetPath,
            timestamp: DateTime.now(),
            errorDetail:
                'Sin permisos de escritura en el directorio seleccionado. '
                'Verifica los permisos de almacenamiento de la app en Ajustes del sistema. '
                'Error: $e',
          );
        }

        final pendingRows = await _db.queryPendingEvidenceWithInfo();
        final total = pendingRows.length;

        if (total == 0) {
          return TransferResult(
            totalTransferred: 0,
            totalFailed: 0,
            destinationPath: targetPath,
            timestamp: DateTime.now(),
          );
        }

        debugPrint('[TransferIO] Pending evidences: $total');
        for (final r in pendingRows) {
          try {
            debugPrint(
              '[TransferIO] Pending item id=${r['id']} file=${r['file_path']} invoice=${r['invoice_number']} container=${r['container_id']}',
            );
          } catch (_) {}
        }

        for (int i = 0; i < pendingRows.length; i++) {
          final row = pendingRows[i];
          try {
            final filePath = row['file_path'] as String;
            final containerId =
                row['container_id'] as String? ?? 'SIN-CONTAINER';
            final invoiceNumber =
                row['invoice_number'] as String? ?? 'SIN-INVOICE';
            final evidenceId = row['id'] as String;

            final localFile = File(filePath);
            final rowIndex = row['row_index'] ?? 1;
            debugPrint(
              '[TransferIO] Procesando evidenceId=$evidenceId file=$filePath invoice=$invoiceNumber container=$containerId rowIndex=$rowIndex',
            );

            if (!await localFile.exists()) {
              debugPrint(
                '[TransferIO] Archivo no existe en disco, marcando como sincronizado para limpieza: $filePath (evidenceId=$evidenceId)',
              );
              await _db.updateEvidenceSyncStatus(evidenceId, true);
              failed++;
              continue;
            }

            // Crear estructura de carpetas: targetPath/Container/Invoice/fila_$row/
            final destDir = Directory(
              p.join(targetPath, containerId, invoiceNumber, 'fila_$rowIndex'),
            );
            if (!await destDir.exists()) {
              await destDir.create(recursive: true);
            }

            final fileName = p.basename(filePath);
            final destPath = p.join(destDir.path, fileName);

            final bytes = await localFile.readAsBytes();
            final destFile = File(destPath);
            await destFile.writeAsBytes(bytes, flush: true);

            if (!await destFile.exists()) {
              debugPrint(
                '[TransferIO] Archivo no verificado en destino: $destPath',
              );
              failed++;
              lastError = 'Archivo no se pudo verificar en destino: $fileName';
              continue;
            }

            onProgress(i + 1, total, fileName);
            await _db.updateEvidenceSyncStatus(evidenceId, true);

            transferred++;
          } catch (e, st) {
            debugPrint('Error transfiriendo archivo: $e\n$st');
            lastError = e.toString();
            failed++;
          }
        }

        // Registrar el traspaso en la tabla de logs
        if (transferred > 0) {
          final log = TransferLogModel(
            id: const Uuid().v4(),
            destinationPath: targetPath,
            fileCount: transferred,
            transferType: 'external',
            timestamp: DateTime.now(),
            deviceId: deviceId,
          );
          await _db.insertTransferLog(log.toMap());
        }

        return TransferResult(
          totalTransferred: transferred,
          totalFailed: failed,
          destinationPath: targetPath,
          timestamp: DateTime.now(),
          errorDetail: failed > 0 ? lastError : null,
        );
      } catch (e) {
        debugPrint('Transfer Error: $e');
        return TransferResult(
          totalTransferred: transferred,
          totalFailed: failed + 1,
          destinationPath: targetPath,
          timestamp: DateTime.now(),
          errorDetail: e.toString(),
        );
      }
    });
  }
}
