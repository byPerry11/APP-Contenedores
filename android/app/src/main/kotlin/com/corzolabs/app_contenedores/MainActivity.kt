package com.corzolabs.app_contenedores

import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import androidx.documentfile.provider.DocumentFile
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity con MethodChannel para operaciones SAF (Storage Access Framework).
 *
 * SAF es la ÚNICA forma confiable de escribir a dispositivos USB/OTG
 * en Android 11+ (API 30+), especialmente en dispositivos Samsung.
 * dart:io NO puede escribir a /storage/XXXX-XXXX/ incluso con
 * MANAGE_EXTERNAL_STORAGE otorgado.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.corzolabs.app_contenedores/saf"
        private const val REQUEST_CODE_OPEN_DIRECTORY = 42
        private const val PREFS_NAME = "saf_prefs"
        private const val KEY_PERSISTED_URI = "persisted_tree_uri"
        private const val KEY_DISPLAY_NAME = "persisted_display_name"
    }

    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickDirectory"     -> pickDirectory(result)
                    "writeFile"         -> writeFile(call, result)
                    "getPersistedUri"   -> getPersistedUri(result)
                    "clearPersistedUri" -> clearPersistedUri(result)
                    "checkUriAccess"    -> checkUriAccess(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    // ─── SAF: Abrir selector de directorio ──────────────────────────

    /**
     * Abre el selector de documentos del sistema para que el usuario
     * elija una carpeta destino (incluyendo USB/OTG).
     *
     * Retorna un Map con { "uri": String, "displayName": String } o null si cancela.
     */
    private fun pickDirectory(result: MethodChannel.Result) {
        pendingResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
            )
        }
        startActivityForResult(intent, REQUEST_CODE_OPEN_DIRECTORY)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == REQUEST_CODE_OPEN_DIRECTORY) {
            val result = pendingResult
            pendingResult = null

            if (resultCode == RESULT_OK && data?.data != null) {
                val treeUri = data.data!!

                // Tomar permisos persistentes para que sobrevivan reinicios
                try {
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    )
                } catch (e: SecurityException) {
                    result?.error("PERMISSION_ERROR",
                        "No se pudieron tomar permisos persistentes: ${e.message}", null)
                    return
                }

                // Obtener nombre legible del directorio
                val docFile = DocumentFile.fromTreeUri(this, treeUri)
                val displayName = docFile?.name ?: treeUri.lastPathSegment ?: "Externo"

                // Guardar en SharedPreferences
                getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit().apply {
                    putString(KEY_PERSISTED_URI, treeUri.toString())
                    putString(KEY_DISPLAY_NAME, displayName)
                    apply()
                }

                result?.success(mapOf(
                    "uri" to treeUri.toString(),
                    "displayName" to displayName
                ))
            } else {
                // Usuario canceló
                result?.success(null)
            }
        }
    }

    // ─── SAF: Escribir archivo ──────────────────────────────────────

    /**
     * Escribe un archivo en el árbol SAF seleccionado.
     *
     * Argumentos:
     * - uri: String → URI del árbol SAF base
     * - relativePath: String → ruta relativa, ej: "INV-001/CONT-A/foto.jpg"
     * - bytes: ByteArray → contenido del archivo
     *
     * Crea directorios intermedios automáticamente.
     */
    private fun writeFile(call: MethodCall, result: MethodChannel.Result) {
        try {
            val uriString = call.argument<String>("uri")
                ?: return result.error("INVALID_ARG", "uri es requerido", null)
            val relativePath = call.argument<String>("relativePath")
                ?: return result.error("INVALID_ARG", "relativePath es requerido", null)
            val bytes = call.argument<ByteArray>("bytes")
                ?: return result.error("INVALID_ARG", "bytes es requerido", null)

            val treeUri = Uri.parse(uriString)
            val baseDoc = DocumentFile.fromTreeUri(this, treeUri)
                ?: return result.error("URI_ERROR",
                    "No se pudo acceder al URI: $uriString", null)

            // Crear directorios intermedios
            val pathParts = relativePath.split("/")
            var currentDir = baseDoc

            for (i in 0 until pathParts.size - 1) {
                val dirName = pathParts[i]
                val existing = currentDir.findFile(dirName)
                currentDir = if (existing != null && existing.isDirectory) {
                    existing
                } else {
                    currentDir.createDirectory(dirName)
                        ?: return result.error("DIR_ERROR",
                            "No se pudo crear directorio: $dirName", null)
                }
            }

            // Determinar MIME type
            val fileName = pathParts.last()
            val mimeType = when {
                fileName.endsWith(".jpg", true) || fileName.endsWith(".jpeg", true) -> "image/jpeg"
                fileName.endsWith(".png", true) -> "image/png"
                fileName.endsWith(".mp4", true) -> "video/mp4"
                fileName.endsWith(".webp", true) -> "image/webp"
                else -> "application/octet-stream"
            }

            // Eliminar archivo existente si hay uno con el mismo nombre
            currentDir.findFile(fileName)?.delete()

            // Crear y escribir el archivo
            val newFile = currentDir.createFile(mimeType, fileName)
                ?: return result.error("FILE_ERROR",
                    "No se pudo crear archivo: $fileName", null)

            contentResolver.openOutputStream(newFile.uri)?.use { outputStream ->
                outputStream.write(bytes)
                outputStream.flush()
            } ?: return result.error("STREAM_ERROR",
                "No se pudo abrir OutputStream para: $fileName", null)

            result.success(true)

        } catch (e: Exception) {
            result.error("WRITE_ERROR", "Error escribiendo archivo: ${e.message}", null)
        }
    }

    // ─── SAF: URI persistido ────────────────────────────────────────

    /**
     * Retorna el URI persistido guardado (si existe).
     * Retorna Map { "uri": String, "displayName": String } o null.
     */
    private fun getPersistedUri(result: MethodChannel.Result) {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val uri = prefs.getString(KEY_PERSISTED_URI, null)
        val name = prefs.getString(KEY_DISPLAY_NAME, null)

        if (uri != null) {
            result.success(mapOf(
                "uri" to uri,
                "displayName" to (name ?: "Externo")
            ))
        } else {
            result.success(null)
        }
    }

    /**
     * Limpia el URI persistido.
     */
    private fun clearPersistedUri(result: MethodChannel.Result) {
        // Liberar permisos persistentes si los hay
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val uriString = prefs.getString(KEY_PERSISTED_URI, null)
        if (uriString != null) {
            try {
                val uri = Uri.parse(uriString)
                contentResolver.releasePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
            } catch (_: Exception) { /* Ignorar si ya no hay permiso */ }
        }

        prefs.edit().apply {
            remove(KEY_PERSISTED_URI)
            remove(KEY_DISPLAY_NAME)
            apply()
        }
        result.success(true)
    }

    /**
     * Verifica si un URI persistido aún tiene acceso válido.
     */
    private fun checkUriAccess(call: MethodCall, result: MethodChannel.Result) {
        val uriString = call.argument<String>("uri")
            ?: return result.success(false)

        try {
            val uri = Uri.parse(uriString)
            val doc = DocumentFile.fromTreeUri(this, uri)
            result.success(doc != null && doc.canWrite())
        } catch (e: Exception) {
            result.success(false)
        }
    }
}
