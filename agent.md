# Agent Guidelines - Sistema de Evidencia de Embarques

Este documento registra los errores cometidos durante la fase inicial de desarrollo y proporciona reglas para evitar romper el proyecto en el futuro.

## 🚫 Qué NO hacer (Lecciones Aprendidas)

1.  **NO eliminar `import 'package:flutter/material.dart'`**: Aunque se use `shadcn_ui`, este paquete no exporta todos los tipos de Material. Si se usan `Colors`, `EdgeInsets`, `FontWeight` o `MaterialApp`, se **DEBE** mantener el import de material.
2.  **NO asumir que los nombres de iconos son idénticos**: La librería `lucide_icons_flutter` (usada por Shadcn UI) puede tener nombres diferentes a `lucide_icons` (ej. `moreVertical` vs `ellipsisVertical`, `checkCircle` vs `circleCheck`). Siempre verificar los símbolos con el analizador.
3.  **NO realizar limpiezas de imports a ciegas**: Antes de eliminar una dependencia del `pubspec.yaml`, comprobar que la alternativa exporta exactamente los mismos símbolos para evitar errores masivos de "Undefined name".
4.  **NO ignorar el analizador en cambios de UI**: Ante cualquier cambio en widgets base (como el cambio de `ShadcnApp` a `ShadApp`), ejecutar `flutter analyze` inmediatamente para detectar degradaciones en cascada.

## ✅ Mejores Prácticas para este Proyecto

1.  **Importaciones Estándar**:
    ```dart
    import 'package:flutter/material.dart';
    import 'package:shadcn_ui/shadcn_ui.dart';
    import 'package:flutter_riverpod/flutter_riverpod.dart';
    ```
2.  **Uso de Opacidad**: Usar `.withValues(alpha: 0.x)` en lugar de `.withOpacity(0.x)` para cumplir con las versiones más recientes de Flutter (SDK 3.2x+).
3.  **Configuración de Orientación**: Siempre respetar que la App corre exclusivamente en **Landscape** para tablets de 11".
