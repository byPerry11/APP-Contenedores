# Implementación de Mejoras en la App de Evidencias

Este plan describe las modificaciones necesarias para agregar el modo de uso vertical (filas), control de flash y la nueva gestión de almacenamiento local de evidencias.

## User Review Required

> [!IMPORTANT]
> **Cambio en el Flujo de Sincronización:**
> Actualmente los archivos se eliminan automáticamente del dispositivo al sincronizarse o transferirse. Con este cambio, **los archivos permanecerán en la memoria del dispositivo** para poder seguir viéndolos en la app. La única forma de eliminarlos será a través de la nueva opción "Liberar Espacio" en Ajustes. Esto podría llenar el almacenamiento del dispositivo más rápido si el usuario no libera espacio periódicamente.

## Proposed Changes

---

### Módulo de Evidencias (Modelos y Estado)

#### [MODIFY] [evidence_model.dart](file:///c:/Users/tagit/source/repos/APP-Contenedores/lib/features/containers/domain/models/evidence_model.dart)
- Agregar el campo `int row` al modelo `EvidenceModel` con un valor por defecto de `1`.
- Actualizar `toMap` y `fromMap` para incluir el campo `row` en la persistencia local (SQLite/JSON).

#### [MODIFY] [evidence_provider.dart](file:///c:/Users/tagit/source/repos/APP-Contenedores/lib/features/containers/presentation/providers/evidence_provider.dart)
- Añadir un estado (`StateProvider` o similar) para controlar la `filaActual` seleccionada en la UI.
- Modificar el método de captura de evidencia para que acepte la fila actual y guarde el archivo en la ruta estructurada: `.../invoiceId/containerId/fila_$row/foto.jpg`.
- Modificar la lógica de sincronización/transferencia para que **NO elimine** el archivo localmente después de subirlo, sino que solo actualice `isSynced = true`.
- Modificar el método de borrado y "Liberar Espacio" para que borre el archivo físico y **elimine completamente** el registro de la base de datos/estado, desapareciendo de la app.

---

### Módulo de Interfaz de Usuario (Cámara y Detalles)

#### [MODIFY] [container_detail.dart](file:///c:/Users/tagit/source/repos/APP-Contenedores/lib/features/containers/presentation/widgets/container_detail.dart)
- Actualizar el layout para el **modo vertical**. La cámara ocupará la mayor parte central, y la **colección de fotos de evidencia será un widget de navegación horizontal por debajo de la cámara**.
- Mover el botón de captura fuera del widget de la cámara, colocándolo **centrado en el borde derecho de la pantalla** para mayor comodidad.
- Añadir en el panel superior (o sobre la cámara) el control de filas: un texto mostrando la fila actual y un botón de **"Fila +"** para incrementarla.
- Actualizar la lógica para que las fotos sigan siendo visibles (`FileImage`) si aún no se han limpiado mediante "Liberar Espacio".

#### [MODIFY] [camera_view.dart](file:///c:/Users/tagit/source/repos/APP-Contenedores/lib/features/camera/presentation/widgets/camera_view.dart)
- Agregar controles para **activar/desactivar el flash** (`FlashMode.off`, `FlashMode.always`, `FlashMode.auto`).
- Integrar un `GestureDetector` sobre el `CameraPreview` para admitir **gestos de pinza (pinch) que hagan Zoom In / Zoom Out**, actualizando el nivel de zoom con `CameraController.setZoomLevel()`.
- Remover el botón de captura flotante interno, ya que será gestionado desde el widget padre (`container_detail.dart`) en el borde derecho.

---

### Módulo de Ajustes y Almacenamiento

#### [MODIFY] [settings_dialog.dart](file:///c:/Users/tagit/source/repos/APP-Contenedores/lib/features/settings/presentation/widgets/settings_dialog.dart)
- Añadir una nueva sección dedicada a **Gestión de Almacenamiento**.
- Crear un widget visual (como una gráfica de barras o circular) que muestre el **almacenamiento total del dispositivo (espacio libre vs ocupado)**. Se utilizarán paquetes como `disk_space_plus` o métodos nativos (platform channels) para obtener estos datos.
- Añadir el botón **"Liberar Espacio"**.
- Al presionar el botón y confirmar, eliminar de la base de datos todos los registros con `isSynced == true` y borrar sus archivos físicos, desapareciendo completamente de la lista.

## Verification Plan

### Automated Tests
- Ejecutar un análisis estático (`flutter analyze`) para confirmar que no hay errores de sintaxis en el manejo del `CameraController` ni en la actualización del `EvidenceModel`.

### Manual Verification
1. **Modo Vertical y Filas**: Navegar a un contenedor, verificar que la fila por defecto es 1. Tomar una foto y revisar el sistema de archivos para confirmar que se guardó en `.../fila_1/`. Presionar "Fila +", tomar otra foto y verificar que se guarda en `.../fila_2/`.
2. **Flash**: Usar el botón de flash en la vista de cámara y comprobar que el dispositivo enciende el flash al capturar.
3. **Retención de Archivos**: Sincronizar las fotos o enviarlas al externo. Verificar que la foto **no** se convierte en un recuadro negro, sino que se mantiene visible.
4. **Liberar Espacio**: Ir a Ajustes, ver el nuevo widget de almacenamiento. Usar "Liberar Espacio", confirmar, y verificar que solo las fotos previamente sincronizadas desaparezcan del almacenamiento local y la UI refleje el cambio.
