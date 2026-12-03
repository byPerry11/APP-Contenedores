# Documentación Maestra: Sistema de Evidencia de Embarques (APP-Contenedores)

*Desarrollado por CorzoLabs - Abril 2026*

## 1. Introducción y Problemática

Este proyecto nace de una necesidad crítica en el sector logístico de exportación. El cliente enfrenta reclamaciones frecuentes por productos dañados en destino, y la falta de un registro visual estandarizado impide determinar la responsabilidad del daño (producción, estibado, transporte o descarga).

**Solución:** Una aplicación de alta fidelidad diseñada para tablets de que actúa como un registro de auditoría visual indisputable mediante la captura sistemática y georeferenciada de evidencia fotográfica.

## 2. Misión

Facilitar la digitalización y el aseguramiento de la evidencia en el manejo de contenedores, proporcionando una herramienta de estética premium que funcione en entornos desconectados (offline-first) y permita la sincronización segura hacia servidores SMB o almacenamiento externo.

## 3. Flujo de Trabajo (Workflow Refactorizado)

El proceso operativo sigue una jerarquía lógica orientada al contenedor como entidad raíz:

1. **Gestión de Contenedores:** El operador inicia escaneando el identificador del contenedor o seleccionándolo de la lista global.
2. **Registro de Facturas (Invoices):** Dentro de un contenedor, se pueden gestionar múltiples facturas asociadas. El usuario crea o selecciona el folio de trabajo activo.
3. **Captura de Evidencia (Sesiones):** Se inicia la captura fotográfica vinculada a la factura específica.
   * Las fotos se marcan automáticamente con un **Watermark** dinámico (ID Contenedor, Folio, Fecha/Hora).
   * Se organizan por "sesiones" con UUID únicos para permitir el trabajo colaborativo desde múltiples dispositivos.
4. **Sincronización y Transferencia:**
   * **SMB:** Transferencia automática a carpetas compartidas en red local siguiendo la estructura: `/Containers/ID_Contenedor/Folio_Invoice/`.
   * **SAF (USB/OTG):** Exportación manual a memorias externas utilizando el Storage Access Framework de Android para máxima compatibilidad.
5. **Cierre y Auditoría:** Una vez sincronizado, el sistema actualiza el manifiesto global para asegurar que la evidencia sea visible para otros operadores.

## 4. Arquitectura y Tecnologías

La aplicación utiliza un stack de última generación para garantizar rendimiento y estética:

* **Core:** Flutter (Dart) con arquitectura **Feature-First**.
* **Gestión de Estado:** [Riverpod 3.x](https://riverpod.dev/) para una reactividad desacoplada.
* **Base de Datos:** SQLite ([sqflite](https://pub.dev/packages/sqflite)) con persistencia offline-first.
* **Interfaz de Usuario (Premium UI):**
  * **Glassmorphism:** Uso de `BackdropFilter` y gradientes suaves para una apariencia moderna.
  * **Shadcn UI:** Componentes de diseño minimalista adaptados para tablets.
  * **Responsive Design:** Navegación unificada que cambia entre panel lateral (Landscape) y barra inferior (Portrait).
* **Servicios:**
  * **SMB Connect:** Protocolo de sincronización con servidores Windows/Linux.
  * **SAF Integration:** Manejo avanzado de permisos para almacenamiento externo en Android 11+.

## 5. Lógica de Negocio y Modelo de Datos

La jerarquía de datos ha sido optimizada para la trazabilidad operativa:

**Jerarquía:** `Container` ➔ `Invoice` ➔ `Session` ➔ `Evidence`

### Estructura de la Base de Datos (SQLite)

| Tabla             | Propósito                                                                      |
| :---------------- | :------------------------------------------------------------------------------ |
| `containers`    | Entidad raíz. Almacena el ID único del contenedor físico.                    |
| `invoices`      | Folios o facturas asociadas al contenedor (Relación 1:N).                      |
| `sessions`      | Agrupadores de ráfagas de fotos (permite múltiples dispositivos por factura). |
| `evidence`      | Registro de cada fotografía, ruta local y estado de sincronización.           |
| `transfer_logs` | Historial de exportaciones y auditoría de sincronización.                     |

## 6. Sincronización Distribuida (Conflict Management)

Para evitar pérdida de datos cuando múltiples tablets trabajan en el mismo contenedor:

* **UUID por Sesión:** Cada dispositivo genera sus propias sesiones de fotos.
* **Manifiesto V2:** El archivo `sync_manifest_v2.json` en el servidor actúa como la "fuente de verdad", fusionando las sesiones de todos los dispositivos para mostrar una galería completa del contenedor/factura.

## 7. Diseño de Interfaz (UX/UI)

* **Modo Cámara Optimizado:** Interfaz limpia que maximiza el área de visión y ajusta los controles según la orientación.
* **Master-Detail Flow:** Navegación fluida desde la lista de contenedores hasta el detalle de cada fotografía.
* **Feedback Inmediato:** Indicadores visuales de sincronización (Pendiente vs. Respaldado) y alertas sobre evidencias no sincronizadas al intentar borrar datos.

## 8. Estructura del Código (`lib/`)

```text
lib/
├── core/               # Temas, constantes y utilidades globales
├── features/
│   ├── containers/     # Módulos de Contenedores e Invoices (Data, Domain, Presentation)
│   ├── camera/         # Lógica de captura, watermark y post-procesamiento
│   ├── settings/       # Configuración de red, dispositivo y credenciales
│   └── sync/           # Servicios de transferencia SMB y SAF
└── main.dart           # Inicialización y punto de entrada
```
