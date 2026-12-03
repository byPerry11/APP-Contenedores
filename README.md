# APP-Contenedores — Sistema de Evidencia de Embarques

> **Desarrollado por CorzoLabs — Abril 2026**  
> App para tablets diseñada como registro de auditoría visual indisputable de la carga en contenedores de exportación.

[![Flutter](https://img.shields.io/badge/Flutter-3.10.3+-blue?logo=flutter)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.x-blue?logo=dart)](https://dart.dev/)
[![Riverpod](https://img.shields.io/badge/Riverpod-3.x-blue)](https://riverpod.dev/)
[![SQLite](https://img.shields.io/badge/SQLite-offline--first-blue)](https://pub.dev/packages/sqflite)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 📖 Sobre el proyecto

Este proyecto nace de una necesidad crítica en el sector logístico de exportación: los clientes enfrentan reclamaciones frecuentes por productos dañados en destino, y la falta de un registro visual estandarizado impide determinar la responsabilidad del daño (producción, estibado, transporte o descarga).

**APP-Contenedores** es una aplicación de alta fidelidad que actúa como un registro de auditoría visual mediante la captura sistemática y georeferenciada de evidencia fotográfica por contenedor, factura y sesión. Funciona **offline-first** (sin conexión a internet) y permite la sincronización segura hacia servidores **SMB** o almacenamiento externo **SAF (USB/OTG)**.

Está optimizada para **tablets de 11" en modo Landscape**.

---

## ✨ Funcionalidades principales

| Módulo | Descripción |
|--------|-------------|
| **Gestión de contenedores** | Escaneo o selección del ID del contenedor desde la lista global (entidad raíz). |
| **Facturas (Invoices)** | Gestión de múltiples facturas asociadas a un contenedor; se crea o selecciona el folio de trabajo activo. |
| **Captura de evidencia** | Sesiones fotográficas vinculadas a una factura con **watermark dinámico** (ID contenedor, folio, fecha/hora). |
| **Organización por filas** | Las fotos se organizan por filas (`fila_1`, `fila_2`, …) para trabajo colaborativo desde múltiples dispositivos. |
| **Cámara optimizada** | Interfaz limpia con pantalla máxima, control de flash, gestos de pinza para zoom y botón de captura en el borde derecho. |
| **Sincronización SMB** | Transferencia automática a carpetas compartidas en red local (`/Containers/ID_Contenedor/Folio_Invoice/`). |
| **Exportación SAF** | Exportación manual a memorias externas (USB/OTG) mediante Storage Access Framework de Android 11+. |
| **Manifiesto de sincronización** | Archivo `sync_manifest_v2.json` como fuente de verdad que fusiona sesiones de todos los dispositivos. |
| **Gestión de almacenamiento** | Widget de uso de disco y botón "Liberar Espacio" para borrar evidencia ya sincronizada. |
| **Offline-first** | Base de datos SQLite local (`sqflite`) que permite trabajar sin conexión y sincronizar después. |

---
<img width="2560" height="1600" alt="01-lista-contenedores-portrait" src="https://github.com/user-attachments/assets/e1ad6d42-2831-4ec7-9f25-7e1bef55ae22" />

---
## 🏗 Stack tecnológico

- **Framework:** Flutter (Dart) — SDK `^3.10.3`
- **Arquitectura:** Feature-First (capas Data, Domain, Presentation por módulo)
- **Gestión de estado:** Riverpod 3.x (`flutter_riverpod`, `riverpod_annotation`)
- **Base de datos local:** SQLite mediante `sqflite` + `path_provider` + `path`
- **Interfaz de usuario:** `shadcn_ui` con glassmorphism (`BackdropFilter`), gradientes y diseño responsivo
- **Cámara:** `camera` (preview, flash, zoom por gestos de pinza)
- **Imágenes:** `extended_image`, `image`, `uuid`, `shared_preferences`
- **Sincronización/almacenamiento:** `smb_connect` (SMB), `file_picker`, `permission_handler`, `storage_space`, `mobile_scanner`
- **Build runner:** `build_runner` para generación de código (Riverpod)

---

## 📐 Arquitectura y modelo de datos

La jerarquía de datos está optimizada para la trazabilidad operativa:

```
Container → Invoice → Session → Evidence
```

| Tabla | Propósito |
|-------|-----------|
| `containers` | Entidad raíz. Almacena el ID único del contenedor físico. |
| `invoices` | Folios o facturas asociadas al contenedor (relación 1:N). |
| `sessions` | Agrupadores de ráfagas de fotos (permite múltiples dispositivos por factura). |
| `evidence` | Registro de cada fotografía, ruta local y estado de sincronización. |
| `transfer_logs` | Historial de exportaciones y auditoría de sincronización. |

### Estructura del código (`lib/`)

```text
lib/
├── main.dart                 # Punto de entrada e inicialización
├── core/                     # Temas, constantes y utilidades globales
└── features/
    ├── containers/           # Contenedores e Invoices (Data, Domain, Presentation)
    ├── camera/               # Lógica de captura, watermark y post-procesamiento
    ├── settings/             # Configuración de red, dispositivo y credenciales
    └── sync/                 # Servicios de transferencia SMB y SAF
```

---

## 🚀 Comenzando

### Requisitos previos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.10.3 o superior
- Dart 3.x
- Android Studio / Xcode (para emuladores o dispositivos físicos)
- Un servidor SMB compartido (opcional, para sincronización en red local)

### Instalación y ejecución

```bash
# 1. Clonar el repositorio
git clone https://github.com/CorzoLabs/APP-Contenedores.git
cd APP-Contenedores

# 2. Obtener dependencias
flutter pub get

# 3. Generar código (Riverpod, build_runner)
flutter pub run build_runner build

# 4. Ejecutar la aplicación
flutter run
```

> **Nota:** La app está configurada para no publicarse en `pub.dev` (`publish_to: 'none'`), ya que es un proyecto privado del cliente.

---

## 🔄 Flujo de trabajo (resumido)

1. **Contenedor:** El operador escanea o selecciona el ID del contenedor.
2. **Factura:** Se crea o selecciona el folio de trabajo activo dentro del contenedor.
3. **Sesión:** Se inicia la captura fotográfica vinculada a esa factura. Las fotos llevan un watermark dinámico y un UUID de sesión único.
4. **Sincronización:** La evidencia se transfiere automáticamente por SMB o se exporta manualmente por USB/OTG (SAF).
5. **Cierre y auditoría:** El manifiesto global (`sync_manifest_v2.json`) se actualiza para que la evidencia sea visible para otros operadores.

---

## 🧪 Desarrollo y pruebas

```bash
# Análisis estático
flutter analyze

# Pruebas unitarias y de widgets
flutter test

# Formateo de código
dart format .
```

Consulta `DOCUMENTACION.md` para la documentación maestra del sistema y `agent.md` para las directrices y lecciones aprendidas del equipo de desarrollo.

---

## 📄 Licencia

Este proyecto está bajo la Licencia MIT. Consulta el archivo `LICENSE` para más información.

---

## 👥 Contacto

**[CorzoLabs](https://www.linkedin.com/in/eduardo-corzo-25946023a/)** — Desarrollo de software a la medida  
Abril 2026
