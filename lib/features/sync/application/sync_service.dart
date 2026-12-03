import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:smb_connect/smb_connect.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:app_contenedores/features/containers/data/database_helper.dart';
import 'package:app_contenedores/features/containers/domain/models/evidence_model.dart';
import 'package:app_contenedores/features/settings/presentation/providers/settings_provider.dart';
import 'package:app_contenedores/core/services/storage_mutex.dart';

class SyncService {
  final DatabaseHelper _db = DatabaseHelper();

  Future<bool> syncPendingEvidence(SettingsState settings) async {
    return storageMutex.execute(() async {
      if (settings.networkPath.isEmpty) return false;

      SmbConnect? connection;
      try {
        final unsynced = await _db.queryUnsyncedEvidence();

      // 1. Descomponer ruta (IP/Share)
      final parts = settings.networkPath.replaceAll('\\', '/').split('/');
      final host = parts[0];
      final shareRoot = parts.length > 1 ? '/${parts.sublist(1).join('/')}' : '';

      // 2. Conectar
      connection = await SmbConnect.connectAuth(
        host: host,
        domain: "",
        username: settings.smbUser,
        password: settings.smbPass,
      );

      // --- FASE PULL: Sincronizar Contenedores/Invoices de otros dispositivos ---
      await _pullManifest(connection, shareRoot);

      if (unsynced.isEmpty) return true;

      for (final row in unsynced) {
        final evidence = EvidenceModel.fromMap(row);
        final syncInfo = await _getSyncInfoForSession(evidence.sessionId);
        if (syncInfo == null) continue;

        final containerId = syncInfo['container_id'] ?? 'SIN-CONTAINER';
        final invoiceNumber = syncInfo['invoice_number'] ?? 'G-GENERAL';
        
        // Nueva Estructura: Containers/id_contenedor/NumeroFactura/
        final remoteDirPath = '$shareRoot/Containers/$containerId/$invoiceNumber';
        final fileName = '${evidence.id}.png';

        // Asegurar carpetas
        await _ensureDir(connection, '$shareRoot/Containers');
        await _ensureDir(connection, '$shareRoot/Containers/$containerId');
        await _ensureDir(connection, remoteDirPath);

        // 3. Subir archivo
        final localFile = File(evidence.filePath);
        if (!await localFile.exists()) continue;

        final remoteFile = await connection.createFile('$remoteDirPath/$fileName');
        final writer = await connection.openWrite(remoteFile);
        await writer.addStream(localFile.openRead());
        await writer.flush();
        await writer.close();

        // 4. Actualizar local
        await _db.updateEvidenceSyncStatus(evidence.id, true);
      }

      // 5. Actualizar Manifiesto
      await _updateManifest(connection, shareRoot, settings.deviceId);

      return true;
    } catch (e) {
      debugPrint('Sync Error: $e');
      return false;
    } finally {
      await connection?.close();
    }
    });
  }

  Future<void> _ensureDir(SmbConnect conn, String path) async {
    try {
      final folder = await conn.file(path);
      if (!folder.isExists) {
        await conn.createFolder(path);
      }
    } catch (e) {
      debugPrint('Error asegurando directorio: $e');
    }
  }

  Future<Map<String, dynamic>?> _getSyncInfoForSession(String sessionId) async {
    final db = await _db.database;
    final results = await db.rawQuery('''
      SELECT c.container_id, i.number as invoice_number FROM sessions s
      JOIN invoices i ON s.invoice_id = i.id
      JOIN containers c ON i.container_id = c.id
      WHERE s.id = ?
    ''', [sessionId]);
    return results.isNotEmpty ? results.first : null;
  }

  // Descarga y sincroniza metadatos básicos de otros dispositivos
  Future<void> _pullManifest(SmbConnect conn, String shareRoot) async {
    final manifestPath = '$shareRoot/sync_manifest_v2.json';
    try {
      final mFile = await conn.file(manifestPath);
      if (!mFile.isExists) return;

      final stream = await conn.openRead(mFile);
      final bytes = await stream.reduce((a, b) => Uint8List.fromList([...a, ...b]));
      final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

      // Iterar sobre Contenedores en el manifiesto
      for (final containerKey in manifest.keys) {
        final containerData = manifest[containerKey] as Map<String, dynamic>;
        
        // 1. Asegurar Contenedor localmente
        final cMaps = await _db.queryAllContainers();
        if (!cMaps.any((m) => m['container_id'] == containerKey)) {
          await _db.insertContainer({
            'id': containerData['id'] ?? const Uuid().v4(),
            'container_id': containerKey,
            'status': 'inProgress',
            'created_at': containerData['created_at'] ?? DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          });
        }

        final localContainer = (await _db.queryAllContainers()).firstWhere((m) => m['container_id'] == containerKey);
        
        // 2. Asegurar Invoices
        final invoices = containerData['invoices'] as Map<String, dynamic>? ?? {};
        for (final iNumber in invoices.keys) {
          final iData = invoices[iNumber] as Map<String, dynamic>;
          final iMaps = await _db.queryInvoicesByContainer(localContainer['id']);
          
          if (!iMaps.any((m) => m['number'] == iNumber)) {
            await _db.insertInvoice({
              'id': iData['id'] ?? const Uuid().v4(),
              'number': iNumber,
              'container_id': localContainer['id'],
              'status': 'inProgress',
              'created_at': DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Pull error: $e');
    }
  }

  Future<void> _updateManifest(SmbConnect conn, String shareRoot, String deviceId) async {
    final manifestPath = '$shareRoot/sync_manifest_v2.json';
    Map<String, dynamic> manifest = {};

    // 1. Cargar existente
    try {
      final mFile = await conn.file(manifestPath);
      if (mFile.isExists) {
        final stream = await conn.openRead(mFile);
        final bytes = await stream.reduce((a, b) => Uint8List.fromList([...a, ...b]));
        manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error leyendo manifiesto existente: $e');
    }

    // 2. Fusionar datos jerárquicamente: Container -> Invoice -> Sessions
    final db = await _db.database;
    final containers = await db.query('containers');
    
    for (final cRow in containers) {
      final cId = cRow['container_id'] as String;
      if (!manifest.containsKey(cId)) {
        manifest[cId] = {
          'id': cRow['id'],
          'created_at': cRow['created_at'],
          'invoices': {}
        };
      }

      final invoices = await db.query('invoices', where: 'container_id = ?', whereArgs: [cRow['id']]);
      for (final iRow in invoices) {
        final iNumber = iRow['number'] as String;
        final manifestContainer = manifest[cId]['invoices'] as Map<String, dynamic>;
        
        if (!manifestContainer.containsKey(iNumber)) {
          manifestContainer[iNumber] = {
            'id': iRow['id'],
            'sessions': []
          };
        }

        final sessions = await db.query('sessions', where: 'invoice_id = ?', whereArgs: [iRow['id']]);
        for (final sRow in sessions) {
          final sessionId = sRow['id'] as String;
          final sessionUuid = sRow['session_uuid'] as String;
          final List sessionsList = manifestContainer[iNumber]['sessions'] as List;
          
          if (!sessionsList.any((s) => (s as Map)['session_uuid'] == sessionUuid)) {
            final count = Sqflite.firstIntValue(await db.rawQuery(
              'SELECT COUNT(*) FROM evidence WHERE session_id = ? AND is_synced = 1',
              [sessionId],
            )) ?? 0;

            if (count > 0) {
              sessionsList.add({
                'session_uuid': sessionUuid,
                'device_id': deviceId,
                'timestamp': sRow['timestamp'] as String,
                'photo_count': count,
              });
            }
          }
        }
      }
    }

    // 3. Subir
    try {
      final mFileNew = await conn.createFile(manifestPath);
      final writer = await conn.openWrite(mFileNew);
      writer.add(utf8.encode(jsonEncode(manifest)));
      await writer.flush();
      await writer.close();
    } catch (e) {
       debugPrint('Manifest update error: $e');
    }
  }
}
