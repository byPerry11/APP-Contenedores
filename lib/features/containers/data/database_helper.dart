import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'contenedores_v2.db');
    return await openDatabase(
      path,
      version: 4, // Incrementado a 4 para forzar actualización de esquema
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 4) {
      // Si venimos de una versión vieja o corrupta, lo más seguro para este refactor masivo
      // es recrear las tablas críticas si faltan columnas.
      // Pero como ya implementamos resetDatabase, podemos forzar un drop/create aquí.
      await db.execute('DROP TABLE IF EXISTS evidence');
      await db.execute('DROP TABLE IF EXISTS sessions');
      await db.execute('DROP TABLE IF EXISTS invoices');
      await db.execute('DROP TABLE IF EXISTS containers');
      await db.execute('DROP TABLE IF EXISTS transfer_logs');
      await _onCreate(db, newVersion);
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // Tabla de Contenedores (RAÍZ)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS containers (
        id TEXT PRIMARY KEY,
        container_id TEXT UNIQUE,
        status TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    // Tabla de Facturas (Hija de Contenedores)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS invoices (
        id TEXT PRIMARY KEY,
        number TEXT UNIQUE,
        container_id TEXT,
        status TEXT,
        created_at TEXT,
        updated_at TEXT,
        FOREIGN KEY (container_id) REFERENCES containers (id)
      )
    ''');

    // Tabla de Sesiones (Vinculada a Invoice)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sessions (
        id TEXT PRIMARY KEY,
        invoice_id TEXT,
        session_uuid TEXT,
        device_id TEXT,
        timestamp TEXT,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id)
      )
    ''');
    
    // Tabla de Evidencia (Fotos)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS evidence (
        id TEXT PRIMARY KEY,
        session_id TEXT,
        file_path TEXT,
        timestamp TEXT,
        is_synced INTEGER DEFAULT 0,
        row_index INTEGER DEFAULT 1,
        FOREIGN KEY (session_id) REFERENCES sessions (id)
      )
    ''');

    // Tabla de Registros de Transferencia
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transfer_logs (
        id TEXT PRIMARY KEY,
        destination_path TEXT,
        file_count INTEGER,
        transfer_type TEXT,
        timestamp TEXT,
        device_id TEXT
      )
    ''');
  }

  // Método para resetear la base de datos
  Future<void> resetDatabase() async {
    final db = await database;
    await db.execute('DROP TABLE IF EXISTS evidence');
    await db.execute('DROP TABLE IF EXISTS sessions');
    await db.execute('DROP TABLE IF EXISTS invoices');
    await db.execute('DROP TABLE IF EXISTS containers');
    await db.execute('DROP TABLE IF EXISTS transfer_logs');
    await _onCreate(db, 4);
  }

  // --- Operaciones de Contenedores (RAÍZ) ---
  Future<int> insertContainer(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('containers', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> queryAllContainers() async {
    final db = await database;
    return await db.query('containers', orderBy: 'updated_at DESC');
  }

  // --- Operaciones de Invoices (Hijos) ---
  Future<int> insertInvoice(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('invoices', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> queryInvoicesByContainer(String containerId) async {
    final db = await database;
    return await db.query('invoices', where: 'container_id = ?', whereArgs: [containerId], orderBy: 'updated_at DESC');
  }

  Future<List<Map<String, dynamic>>> queryAllInvoices() async {
    final db = await database;
    return await db.query('invoices', orderBy: 'updated_at DESC');
  }

  // --- Operaciones de Evidencia y Sesiones ---
  Future<int> insertSession(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('sessions', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> querySessionsByInvoice(String invoiceId) async {
    final db = await database;
    return await db.query('sessions', where: 'invoice_id = ?', whereArgs: [invoiceId]);
  }

  Future<int> insertEvidence(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('evidence', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertEvidenceWithSession({
    required Map<String, dynamic> evidenceRow,
    Map<String, dynamic>? sessionRow,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      if (sessionRow != null) {
        await txn.insert('sessions', sessionRow, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await txn.insert('evidence', evidenceRow, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<Map<String, dynamic>>> queryEvidenceBySession(String sessionId) async {
    final db = await database;
    return await db.query('evidence', where: 'session_id = ?', whereArgs: [sessionId]);
  }

  Future<List<Map<String, dynamic>>> queryEvidenceByInvoice(String invoiceId) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT e.* FROM evidence e
      JOIN sessions s ON e.session_id = s.id
      WHERE s.invoice_id = ?
      ORDER BY e.timestamp DESC
    ''', [invoiceId]);
  }

  Future<Map<String, dynamic>?> queryLatestSession(String invoiceId) async {
    final db = await database;
    final results = await db.query(
      'sessions',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    return results.isNotEmpty ? results.first : null;
  }

  Future<List<Map<String, dynamic>>> queryEvidenceForInvoices(List<String> invoiceIds) async {
    if (invoiceIds.isEmpty) return [];
    final db = await database;
    final placeholders = List.filled(invoiceIds.length, '?').join(',');
    
    return await db.rawQuery('''
      SELECT e.* FROM evidence e
      JOIN sessions s ON e.session_id = s.id
      WHERE s.invoice_id IN ($placeholders)
    ''', invoiceIds);
  }

  Future<List<Map<String, dynamic>>> queryUnsyncedEvidence() async {
    final db = await database;
    return await db.query('evidence', where: 'is_synced = 0');
  }

  Future<List<Map<String, dynamic>>> querySyncedEvidence() async {
    final db = await database;
    return await db.query('evidence', where: 'is_synced = 1');
  }

  Future<int> updateEvidenceSyncStatus(String id, bool isSynced) async {
    final db = await database;
    return await db.update(
      'evidence',
      {'is_synced': isSynced ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteEvidence(String id) async {
    final db = await database;
    return await db.delete('evidence', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteInvoicesAndData(List<String> invoiceIds) async {
    if (invoiceIds.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(invoiceIds.length, '?').join(',');

    await db.transaction((txn) async {
      // 1. Obtener IDs de sesiones
      final sessions = await txn.query('sessions', 
        where: 'invoice_id IN ($placeholders)', 
        whereArgs: invoiceIds);
      
      final sessionIds = sessions.map((s) => s['id'] as String).toList();

      if (sessionIds.isNotEmpty) {
        final sPlaceholders = List.filled(sessionIds.length, '?').join(',');
        // 2. Borrar evidencia
        await txn.delete('evidence', where: "session_id IN ($sPlaceholders)", whereArgs: sessionIds);
        // 3. Borrar sesiones
        await txn.delete('sessions', where: "invoice_id IN ($placeholders)", whereArgs: invoiceIds);
      }

      // 4. Borrar invoices
      await txn.delete('invoices', where: "id IN ($placeholders)", whereArgs: invoiceIds);
    });
  }

  Future<void> deleteContainersAndData(List<String> containerInternalIds) async {
    if (containerInternalIds.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(containerInternalIds.length, '?').join(',');

    await db.transaction((txn) async {
      // 1. Obtener facturas asociadas
      final invoices = await txn.query('invoices', 
        where: 'container_id IN ($placeholders)', 
        whereArgs: containerInternalIds);
      
      final invoiceIds = invoices.map((i) => i['id'] as String).toList();

      if (invoiceIds.isNotEmpty) {
        // Usar la lógica de borrado de facturas
        final iPlaceholders = List.filled(invoiceIds.length, '?').join(',');
        
        final sessions = await txn.query('sessions', 
          where: 'invoice_id IN ($iPlaceholders)', 
          whereArgs: invoiceIds);
        
        final sessionIds = sessions.map((s) => s['id'] as String).toList();

        if (sessionIds.isNotEmpty) {
          final sPlaceholders = List.filled(sessionIds.length, '?').join(',');
          await txn.delete('evidence', where: "session_id IN ($sPlaceholders)", whereArgs: sessionIds);
          await txn.delete('sessions', where: "invoice_id IN ($iPlaceholders)", whereArgs: invoiceIds);
        }
        await txn.delete('invoices', where: "container_id IN ($placeholders)", whereArgs: containerInternalIds);
      }

      // 2. Borrar contenedores
      await txn.delete('containers', where: "id IN ($placeholders)", whereArgs: containerInternalIds);
    });
  }

  // --- Logs de Transferencia ---
  Future<int> insertTransferLog(Map<String, dynamic> log) async {
    final db = await database;
    return await db.insert('transfer_logs', log);
  }

  Future<List<Map<String, dynamic>>> queryTransferLogs() async {
    final db = await database;
    return await db.query('transfer_logs', orderBy: 'timestamp DESC');
  }

  // --- Métodos de Utilidad para Transferencia y Limpieza ---
  Future<int> queryPendingEvidenceCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM evidence WHERE is_synced = 0');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<Map<String, dynamic>>> queryPendingEvidenceWithInfo() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT e.*, i.number as invoice_number, c.container_id 
      FROM evidence e
      JOIN sessions s ON e.session_id = s.id
      JOIN invoices i ON s.invoice_id = i.id
      JOIN containers c ON i.container_id = c.id
      WHERE e.is_synced = 0
    ''');
  }

  Future<int> deleteAllSyncedEvidence() async {
    final db = await database;
    return await db.delete('evidence', where: 'is_synced = 1');
  }

  /// Elimina invoices y containers que no tengan evidencias asociadas
  Future<void> cleanEmptyHierarchies() async {
    final db = await database;
    await db.transaction((txn) async {
      // 1. Eliminar sesiones sin evidencia
      await txn.execute('''
        DELETE FROM sessions 
        WHERE id NOT IN (SELECT DISTINCT session_id FROM evidence)
      ''');

      // 2. Eliminar invoices sin sesiones (y por ende sin evidencia)
      await txn.execute('''
        DELETE FROM invoices 
        WHERE id NOT IN (SELECT DISTINCT invoice_id FROM sessions)
      ''');

      // 3. Eliminar contenedores sin invoices
      await txn.execute('''
        DELETE FROM containers 
        WHERE id NOT IN (SELECT DISTINCT container_id FROM invoices)
      ''');
    });
  }

  /// Cuenta cuántas evidencias no están sincronizadas para un set de contenedores
  Future<int> queryUnsyncedCountForContainers(List<String> containerIds) async {
    if (containerIds.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(containerIds.length, '?').join(',');
    final result = await db.rawQuery('''
      SELECT COUNT(*) as count 
      FROM evidence e
      JOIN sessions s ON e.session_id = s.id
      JOIN invoices i ON s.invoice_id = i.id
      WHERE i.container_id IN ($placeholders) AND e.is_synced = 0
    ''', containerIds);
    
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
