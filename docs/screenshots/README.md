# Capturas de pantalla — APP-Contenedores

Capturas tomadas en emulador Android (tablet, API 30) ejecutando la app en modo **landscape** (tablet 11"), tal como está diseñada.

| Archivo | Pantalla |
|---------|----------|
| `01-lista-contenedores-portrait.png` | Pantalla de inicio: lista de contenedores (modo portrait) |
| `02-lista-contenedores-landscape.png` | Lista de contenedores: BY213123 y 44444 (modo landscape) |
| `03-detalle-contenedor.png` | Detalle del contenedor `BY213123` con lista de facturas |
| `04-detalle-factura-camara.png` | Detalle de la factura `gg`: vista de cámara con evidencias `F1` y `F2` |
| `05-captura-evidencia-procesando.png` | Tras presionar `CAP`: procesando evidencia y aplicando marca de agua (watermark dinámico) |

## Flujo capturado

1. Lista de contenedores → se selecciona `BY213123`.
2. Detalle del contenedor → se selecciona la factura `gg`.
3. Vista de cámara con las evidencias ya capturadas (`F1`, `F2`).
4. Se presiona el botón `CAP` (borde derecho) → la app procesa la foto y aplica la marca de agua dinámica (ID contenedor, folio, fecha/hora).

Dispositivo: Medium Tablet (Android 11, API 30) · Orientación: Landscape · App: `com.corzolabs.app_contenedores` debug.
