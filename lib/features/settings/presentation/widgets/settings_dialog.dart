import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:app_contenedores/features/settings/presentation/providers/settings_provider.dart';
import 'package:app_contenedores/features/sync/presentation/providers/transfer_provider.dart';
import 'package:app_contenedores/features/containers/presentation/providers/evidence_provider.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';
import 'package:storage_space/storage_space.dart';

class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key});

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  late TextEditingController _pathController;
  late TextEditingController _idController;
  late TextEditingController _userController;
  late TextEditingController _passController;
  late bool _isNetworkEnabled;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _pathController = TextEditingController(text: settings.networkPath);
    _idController = TextEditingController(text: settings.deviceId);
    _userController = TextEditingController(text: settings.smbUser);
    _passController = TextEditingController(text: settings.smbPass);
    _isNetworkEnabled = settings.isNetworkEnabled;
  }

  @override
  void dispose() {
    _pathController.dispose();
    _idController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final transferState = ref.watch(transferProvider);

    return ShadDialog(
      title: const Text('Configuración del Sistema'),
      description: const Text('Ajustes de almacenamiento, red y dispositivo.'),
      actions: [
        ShadButton.ghost(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ShadButton(
          onPressed: () async {
            await ref
                .read(settingsProvider.notifier)
                .setNetworkEnabled(_isNetworkEnabled);
            await ref
                .read(settingsProvider.notifier)
                .setNetworkPath(_pathController.text);
            await ref
                .read(settingsProvider.notifier)
                .setDeviceId(_idController.text);
            await ref
                .read(settingsProvider.notifier)
                .setCredentials(_userController.text, _passController.text);

            if (context.mounted) {
              Navigator.pop(context);
              ShadToaster.of(context).show(
                const ShadToast(
                  title: Text('Ajustes guardados'),
                  description: Text(
                    'La configuración se ha persistido correctamente.',
                  ),
                ),
              );
            }
          },
          child: const Text('Guardar y Salir'),
        ),
      ],
      child: Container(
        width: 520,
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ═══════════════════════════════════════════
              // SECCIÓN 1: MODO DE ALMACENAMIENTO
              // ═══════════════════════════════════════════
              _buildSectionHeader(
                'MODO DE ALMACENAMIENTO',
                LucideIcons.hardDrive,
              ),
              const SizedBox(height: 12),

              // Switch de Red
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isNetworkEnabled
                        ? AppTheme.primaryColor.withValues(alpha: 0.3)
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isNetworkEnabled
                              ? LucideIcons.wifi
                              : LucideIcons.wifiOff,
                          size: 20,
                          color: _isNetworkEnabled
                              ? AppTheme.primaryColor
                              : Colors.white38,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Almacenamiento en Red',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: _isNetworkEnabled
                                  ? Colors.white
                                  : Colors.white60,
                            ),
                          ),
                        ),
                        ShadSwitch(
                          value: _isNetworkEnabled,
                          onChanged: (value) {
                            setState(() {
                              _isNetworkEnabled = value;
                            });
                          },
                        ),
                      ],
                    ),

                    // Campos SMB (solo visibles cuando red activa)
                    AnimatedCrossFade(
                      firstChild: Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ruta de Red (Servidor/Share)',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ShadInput(
                              controller: _pathController,
                              placeholder: const Text(
                                'Ej: 192.168.1.100/embarques',
                              ),
                              leading: const Padding(
                                padding: EdgeInsets.all(8.0),
                                child: Icon(LucideIcons.network, size: 16),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Usuario SMB',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white60,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ShadInput(controller: _userController),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Contraseña SMB',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white60,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ShadInput(
                                        controller: _passController,
                                        obscureText: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.info,
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.3),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Las evidencias se almacenan localmente en el dispositivo.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                      crossFadeState: _isNetworkEnabled
                          ? CrossFadeState.showFirst
                          : CrossFadeState.showSecond,
                      duration: const Duration(milliseconds: 300),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ═══════════════════════════════════════════
              // SECCIÓN 2: ENVIAR A EXTERNO
              // ═══════════════════════════════════════════
              _buildSectionHeader(
                'ENVIAR A EXTERNO',
                LucideIcons.hardDriveUpload,
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Ruta guardada persistente
                    if (settings.lastExternalPath.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppTheme.primaryColor.withValues(
                              alpha: 0.15,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.folderCheck,
                              size: 16,
                              color: AppTheme.primaryColor.withValues(
                                alpha: 0.7,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Destino guardado:',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.white.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    settings.lastExternalDisplayName.isNotEmpty
                                        ? settings.lastExternalDisplayName
                                        : settings.lastExternalPath,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white.withValues(
                                        alpha: 0.8,
                                      ),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Estado de transferencia
                    _buildTransferContent(
                      transferState,
                      settings.lastExternalPath,
                    ),

                    const SizedBox(height: 12),

                    // Texto informativo
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.info,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Selecciona la carpeta destino para copiar las evidencias con estructura Invoice/Container/. '
                            'La ruta seleccionada se recordará para futuras transferencias.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ═══════════════════════════════════════════
              // SECCIÓN 3: GESTIÓN DE ALMACENAMIENTO
              // ═══════════════════════════════════════════
              _buildSectionHeader(
                'GESTIÓN DE ALMACENAMIENTO',
                LucideIcons.database,
              ),
              const SizedBox(height: 12),

              _buildStorageWidget(),

              const SizedBox(height: 24),

              // ═══════════════════════════════════════════
              // SECCIÓN 4: DISPOSITIVO
              // ═══════════════════════════════════════════
              _buildSectionHeader('DISPOSITIVO', LucideIcons.tablet),
              const SizedBox(height: 12),

              const Text(
                'Identificador del Dispositivo',
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
              const SizedBox(height: 6),
              ShadInput(
                controller: _idController,
                placeholder: const Text('Ej: TABLET-A'),
                leading: const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Icon(LucideIcons.tablet, size: 16),
                ),
              ),
              const SizedBox(height: 16),

              // Última Sincronización
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.clock8,
                      size: 20,
                      color: Colors.blueAccent,
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Última Sincronización',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          settings.lastSync != null
                              ? '${settings.lastSync!.day.toString().padLeft(2, '0')}/${settings.lastSync!.month.toString().padLeft(2, '0')}/${settings.lastSync!.year} ${settings.lastSync!.hour.toString().padLeft(2, '0')}:${settings.lastSync!.minute.toString().padLeft(2, '0')}'
                              : 'Nunca',
                          style: TextStyle(
                            fontSize: 14,
                            color: settings.lastSync != null
                                ? Colors.greenAccent
                                : Colors.white.withValues(alpha: 0.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),
              Center(
                child: Column(
                  children: [
                    Text(
                      'V3.1.1',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'by PE-Department',
                      style: TextStyle(
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Construye el contenido dinámico de la sección de transferencia
  /// según el estado actual del TransferProvider.
  Widget _buildTransferContent(TransferState transferState, String lastPath) {
    switch (transferState.status) {
      case TransferStatus.idle:
        // Si hay ruta guardada: mostrar 2 botones (usar guardada / seleccionar nueva)
        // Si no hay ruta guardada: solo botón de seleccionar
        if (lastPath.isNotEmpty) {
          return Column(
            children: [
              ShadButton(
                width: double.infinity,
                onPressed: () =>
                    ref.read(transferProvider.notifier).useLastPath(),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.hardDriveUpload, size: 18),
                    SizedBox(width: 8),
                    Text('Enviar a ruta guardada'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ShadButton.outline(
                width: double.infinity,
                size: ShadButtonSize.sm,
                onPressed: () =>
                    ref.read(transferProvider.notifier).pickDestination(),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.folderSearch, size: 16),
                    SizedBox(width: 8),
                    Text('Seleccionar otra ubicación'),
                  ],
                ),
              ),
            ],
          );
        }
        return ShadButton.outline(
          width: double.infinity,
          onPressed: () =>
              ref.read(transferProvider.notifier).pickDestination(),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.folderSearch, size: 18),
              SizedBox(width: 8),
              Text('Seleccionar carpeta destino'),
            ],
          ),
        );

      case TransferStatus.picking:
        return const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primaryColor,
                  ),
                ),
                SizedBox(width: 12),
                Text(
                  'Preparando selector de archivos...',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          ),
        );

      case TransferStatus.confirming:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.circleAlert,
                    size: 16,
                    color: Colors.amber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Se transferirán ${transferState.totalFiles} evidencias a:',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.folder,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        transferState.targetPath ?? '',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ShadButton.ghost(
                    size: ShadButtonSize.sm,
                    onPressed: () =>
                        ref.read(transferProvider.notifier).cancel(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  ShadButton(
                    size: ShadButtonSize.sm,
                    onPressed: () =>
                        ref.read(transferProvider.notifier).confirmAndExecute(),
                    child: const Row(
                      children: [
                        Icon(LucideIcons.check, size: 14),
                        SizedBox(width: 6),
                        Text('Confirmar'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case TransferStatus.transferring:
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppTheme.primaryColor.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Transfiriendo... ${transferState.currentFile} / ${transferState.totalFiles}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Barra de progreso
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: transferState.progress,
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.primaryColor,
                  ),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              if (transferState.currentFileName != null)
                Text(
                  transferState.currentFileName!,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        );

      case TransferStatus.success:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.greenAccent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.greenAccent.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.circleCheck,
                    size: 18,
                    color: Colors.greenAccent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${transferState.transferredCount ?? 0} archivos transferidos exitosamente.',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.greenAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ShadButton.outline(
                size: ShadButtonSize.sm,
                width: double.infinity,
                onPressed: () => ref.read(transferProvider.notifier).reset(),
                child: const Text('Aceptar'),
              ),
            ],
          ),
        );

      case TransferStatus.error:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.circleX,
                    size: 18,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      transferState.errorMessage ??
                          'Error en la transferencia.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ShadButton.outline(
                size: ShadButtonSize.sm,
                width: double.infinity,
                onPressed: () => ref.read(transferProvider.notifier).reset(),
                child: const Text('Aceptar'),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildStorageWidget() {
    return FutureBuilder<StorageSpace>(
      future: getStorageSpace(
        lowOnSpaceThreshold: 1024 * 1024 * 512, // 512MB
        fractionDigits: 1,
      ),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: LinearProgressIndicator());
        }

        final storage = snapshot.data!;
        final usedPercent = (storage.usagePercent / 100).clamp(0.0, 1.0);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Almacenamiento Interno',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    '${storage.usagePercent.toStringAsFixed(1)}%',
                    style: TextStyle(
                      color: usedPercent > 0.9
                          ? Colors.redAccent
                          : Colors.white60,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: usedPercent,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    usedPercent > 0.9
                        ? Colors.redAccent
                        : AppTheme.primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _storageLabel('Total', storage.totalSize),
                  _storageLabel('Libre', storage.freeSize),
                  _storageLabel('Usado', storage.usedSize),
                ],
              ),
              const SizedBox(height: 20),

              // Botón Liberar Espacio
              ShadButton.outline(
                width: double.infinity,
                onPressed: () async {
                  final proceed = await showShadDialog<bool>(
                    context: context,
                    builder: (context) => ShadDialog(
                      title: const Text('Liberar Espacio'),
                      description: const Text(
                        'Se eliminarán del dispositivo todas las fotos que ya han sido sincronizadas o transferidas. ¿Deseas continuar?',
                      ),
                      actions: [
                        ShadButton.ghost(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancelar'),
                        ),
                        ShadButton.destructive(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Confirmar Borrado'),
                        ),
                      ],
                    ),
                  );

                  if (proceed == true) {
                    final deleted = await ref
                        .read(evidenceProvider.notifier)
                        .clearSyncedSpace();
                    if (context.mounted) {
                      ShadToaster.of(context).show(
                        ShadToast(
                          title: const Text('Espacio Liberado'),
                          description: Text(
                            'Se han eliminado $deleted archivos locales.',
                          ),
                        ),
                      );
                      setState(() {}); // Forzar recarga de storage widget
                    }
                  }
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.trash2, size: 16),
                    SizedBox(width: 8),
                    Text('Liberar Espacio (Solo Sincronizados)'),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _storageLabel(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppTheme.primaryColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppTheme.primaryColor.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}
