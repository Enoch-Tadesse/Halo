import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/update_service.dart';
import '../theme/app_theme.dart';

/// Shows "Update available" and, if accepted, downloads the APK with progress
/// and hands it to the Android installer.
Future<void> showUpdateDialog(BuildContext context, AppUpdate update) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(update: update),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.update});

  final AppUpdate update;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  StreamSubscription<OtaEvent>? _sub;
  bool _downloading = false;
  double? _progress;
  String? _error;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _downloading = true;
      _progress = null;
      _error = null;
    });
    try {
      _sub = OtaUpdate()
          .execute(
            widget.update.apkUrl,
            destinationFilename: widget.update.apkName,
          )
          .listen(
            _onEvent,
            onError: (Object e) => _fail('Download failed: $e'),
          );
    } catch (e) {
      _fail('Download failed: $e');
    }
  }

  void _onEvent(OtaEvent event) {
    if (!mounted) return;
    switch (event.status) {
      case OtaStatus.DOWNLOADING:
        final pct = double.tryParse(event.value ?? '');
        setState(() => _progress = pct == null ? null : pct / 100);
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
        Navigator.of(context).pop();
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _fail(
          'Allow Halo to "install unknown apps" in Android settings, '
          'then try again.',
        );
      case OtaStatus.ALREADY_RUNNING_ERROR:
        break;
      default:
        _fail('Update failed (${event.value ?? event.status.name}).');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
    final sizeMb = u.sizeBytes == null
        ? null
        : (u.sizeBytes! / (1024 * 1024)).toStringAsFixed(1);

    return AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Update available',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Halo ${u.latestVersion} is out — you have ${u.currentVersion}.'
                '${sizeMb == null ? '' : ' ($sizeMb MB)'}\n'
                'Do you want to download and install it?',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppTheme.textPrimary,
                ),
              ),
              if (u.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  "WHAT'S NEW",
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  u.notes,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              if (_downloading) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: _progress,
                    minHeight: 6,
                    color: AppTheme.accentTeal,
                    backgroundColor: AppTheme.surfaceElevated,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _progress == null
                      ? 'Starting download…'
                      : 'Downloading ${(_progress! * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.danger,
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: AppTheme.accentTeal,
                  ),
                  onPressed: () => launchUrl(
                    Uri.parse(u.pageUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Open release page instead'),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _downloading ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppTheme.textSecondary),
          child: const Text('Later'),
        ),
        FilledButton(
          onPressed: _downloading ? null : _start,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accentTeal,
            foregroundColor: AppTheme.background,
          ),
          child: Text(_error == null ? 'Download & install' : 'Try again'),
        ),
      ],
    );
  }
}
