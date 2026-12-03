import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;

// Función de alto nivel requerida para `compute`
Uint8List _fixAndResizeImageIsolate(Uint8List bytes) {
  final img.Image? decodedImg = img.decodeImage(bytes);
  if (decodedImg == null) return bytes;
  
  // 1. Corregir orientación EXIF
  img.Image processed = img.bakeOrientation(decodedImg);
  
  // 2. Redimensionar para optimizar memoria, almacenamiento y tiempo de procesamiento
  // 1600px es resolución HD, más que suficiente para evidencia y mucho más rápida
  if (processed.width > 1600 || processed.height > 1600) {
    if (processed.width > processed.height) {
      processed = img.copyResize(processed, width: 1600);
    } else {
      processed = img.copyResize(processed, height: 1600);
    }
  }
  
  // Codificar de vuelta a JPG
  return img.encodeJpg(processed, quality: 90);
}

class ImageProcessor {
  /// Aplica una marca de agua a la imagen capturada.
  /// Retorna la ruta del nuevo archivo procesado.
  static Future<String> applyWatermark({
    required File imageFile,
    required String containerId,
    required String invoiceNumber,
    required int row,
  }) async {
    try {
      var bytes = await imageFile.readAsBytes();
      
      // Mover el procesamiento síncrono pesado a un Isolate usando compute
      bytes = await compute(_fixAndResizeImageIsolate, bytes);

      // Decodificar la imagen
      final ui.Codec codec = await ui.instantiateImageCodec(bytes);
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ui.Image originalImage = frameInfo.image;

      final recorder = ui.PictureRecorder();
      final ui.Canvas canvas = ui.Canvas(recorder);

      final double width = originalImage.width.toDouble();
      final double height = originalImage.height.toDouble();

      // 1. Dibujar la imagen original
      canvas.drawImage(originalImage, ui.Offset.zero, ui.Paint());

      // 2. Preparar el texto (Formato solicitado)
      final now = DateTime.now();
      final String timestamp = "${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} "
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";
      
      final String watermarkText = "TPV innovation\n"
          "Invoice: $invoiceNumber\n"
          "Contenedor: $containerId\n"
          "Fila: $row\n"
          "Fecha: $timestamp";

      // 3. Estilo de la fuente
      final double fontSize = height * 0.035; // Un poco más pequeño para acomodar más líneas
      
      final ui.ParagraphBuilder builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.left, // Alineación a la izquierda para el bloque de texto
          fontSize: fontSize,
          height: 1.2,
        ),
      );

      builder.pushStyle(ui.TextStyle(
        color: ui.Color.fromRGBO(255, 255, 255, 0.6), // 60% opacidad blanco para mejor legibilidad
        fontWeight: ui.FontWeight.w900,
        shadows: [
          const ui.Shadow(
            blurRadius: 8.0,
            color: ui.Color.fromRGBO(0, 0, 0, 0.8),
            offset: ui.Offset(2, 2),
          ),
        ],
      ));
      
      builder.addText(watermarkText);
      final ui.Paragraph paragraph = builder.build();
      paragraph.layout(ui.ParagraphConstraints(width: width * 0.9));

      // 4. Dibujar el texto en la esquina inferior derecha con un margen
      const double margin = 40.0;
      canvas.drawParagraph(
        paragraph,
        ui.Offset(width - paragraph.width - margin, height - paragraph.height - margin),
      );

      // 5. Convertir el Canvas de vuelta a imagen
      final ui.Picture picture = recorder.endRecording();
      final ui.Image markedImage = await picture.toImage(originalImage.width, originalImage.height);
      
      // Convertir a bytes (usamos JPEG para reducir tamaño)
      final ByteData? byteData = await markedImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception("Error al procesar los bytes de la imagen");
      
      final Uint8List finalBytes = byteData.buffer.asUint8List();

      // 6. Almacenar la imagen final
      final directory = await getApplicationDocumentsDirectory();
      final String fileName = "${containerId}_${DateTime.now().millisecondsSinceEpoch}.png";
      
      // Estructura: invoice/contenedor/fila_$row
      final String evidenceDir = p.join(
        directory.path, 
        'evidence', 
        invoiceNumber.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_'), // Limpiar caracteres inválidos
        containerId.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_'),
        'fila_$row'
      );
      
      final Directory dir = Directory(evidenceDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final String finalPath = p.join(evidenceDir, fileName);
      final File finalFile = File(finalPath);
      await finalFile.writeAsBytes(finalBytes);

      // 7. Limpieza: Eliminar el archivo original temporal (si no es el mismo)
      if (imageFile.path != finalPath) {
        await imageFile.delete();
      }

      // Liberar recursos de memoria gráfica
      originalImage.dispose();
      markedImage.dispose();

      return finalPath;
    } catch (e) {
      debugPrint("Error al procesar marca de agua: $e");
      rethrow;
    }
  }
}
