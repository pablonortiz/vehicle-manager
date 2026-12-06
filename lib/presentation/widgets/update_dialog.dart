import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/app_tone.dart';
import '../../core/theme/app_typography.dart';
import '../../domain/models/app_version.dart';
import '../providers/app_update_provider.dart';
import 'app_notice.dart';

Future<void> showUpdateDialog(BuildContext context, AvailableUpdate update) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Cerrar',
    builder: (_) => UpdateDialog(update: update),
  );
}

/// Ofrece una versión nueva, la descarga con progreso y la entrega al
/// instalador. Si falla, deja copiar el detalle y bajarla desde el navegador.
class UpdateDialog extends ConsumerStatefulWidget {
  final AvailableUpdate update;

  const UpdateDialog({super.key, required this.update});

  @override
  ConsumerState<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<UpdateDialog> {
  int? _percent;
  Object? _error;
  bool _detailCopied = false;

  bool get _downloading => _percent != null;

  Future<void> _install() async {
    setState(() {
      _percent = 0;
      _error = null;
    });
    try {
      await ref
          .read(updateInstallerProvider)
          .install(widget.update.artifact, onProgress: _showProgress);
      // Android: el instalador del sistema ya quedó encima de la app.
      if (mounted) Navigator.pop(context);
    } catch (error) {
      debugPrint('No se pudo instalar la actualización: $error');
      if (mounted) {
        setState(() {
          _percent = null;
          _error = error;
          _detailCopied = false;
        });
      }
    }
  }

  void _showProgress(double progress) {
    final percent = (progress * 100).floor();
    if (mounted && percent != _percent) setState(() => _percent = percent);
  }

  Future<void> _copyDetail() async {
    final installed = await ref.read(packageInfoProvider.future);
    await Clipboard.setData(ClipboardData(
      text: 'Actualización de ${installed.version}+${installed.buildNumber} '
          'a ${widget.update.version.version}+'
          '${widget.update.version.buildNumber} en '
          '${Platform.operatingSystem}: $_error',
    ));
    if (mounted) setState(() => _detailCopied = true);
  }

  Future<void> _openInBrowser() => launchUrl(
        widget.update.artifact.url,
        mode: LaunchMode.externalApplication,
      );

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    return PopScope(
      canPop: !update.mandatory && !_downloading,
      child: AlertDialog(
        title: Text('¿Actualizar a la versión ${update.version.version}?'),
        content: SingleChildScrollView(child: _content(context)),
        actions: _actions(),
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_downloading) return _DownloadProgress(percent: _percent!);
    final notes = widget.update.version.notes?.trim();
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          notes == null || notes.isEmpty
              ? 'Trae mejoras y correcciones.'
              : notes,
          style: AppText.body.copyWith(color: c.text),
        ),
        const Gap(Space.s3),
        Text(
          Platform.isWindows
              ? 'La app se cierra, se actualiza y vuelve a abrirse sola.'
              : 'Cuando termine la descarga, Android te pide confirmar la '
                  'instalación.',
          style: AppText.caption.copyWith(color: c.textMuted),
        ),
        if (widget.update.mandatory) ...[
          const Gap(Space.s3),
          const AppNotice(
            tone: Tone.warning,
            message: 'Esta versión es necesaria para seguir usando la app.',
          ),
        ],
        if (_error != null) ...[
          const Gap(Space.s3),
          AppNotice(
            tone: Tone.danger,
            message: 'No se pudo instalar la actualización. Reintentá o '
                'descargala desde el navegador.',
            actionLabel: _detailCopied ? 'Detalle copiado' : 'Copiar detalle',
            onAction: _copyDetail,
          ),
        ],
      ],
    );
  }

  List<Widget> _actions() {
    if (_downloading) return const [];
    return [
      if (!widget.update.mandatory)
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Más tarde'),
        ),
      if (_error != null)
        OutlinedButton(
          onPressed: _openInBrowser,
          child: const Text('Abrir en el navegador'),
        ),
      FilledButton(
        onPressed: _install,
        child: Text(_error == null ? 'Actualizar' : 'Reintentar'),
      ),
    ];
  }
}

class _DownloadProgress extends StatelessWidget {
  final int percent;

  const _DownloadProgress({required this.percent});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Descargando… $percent %',
          style: AppText.body.copyWith(color: c.text),
        ),
        const Gap(Space.s3),
        LinearProgressIndicator(value: percent / 100),
      ],
    );
  }
}
