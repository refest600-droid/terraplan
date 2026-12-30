import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/services/update_check_service.dart';

class AppUpdateDialog extends StatelessWidget {
  const AppUpdateDialog({super.key, required this.info});

  final AppUpdateInfo info;

  static Future<void> show(BuildContext context, AppUpdateInfo info) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !info.isUpdateRequired,
      builder: (_) => AppUpdateDialog(info: info),
    );
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Open this link in your browser: $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRequired = info.isUpdateRequired;
    final primaryUrl = kIsWeb ? info.webAppUrl : info.androidApkUrl;

    return PopScope(
      canPop: !isRequired,
      child: AlertDialog(
        icon: Icon(
          isRequired
              ? Icons.system_update_rounded
              : Icons.new_releases_rounded,
          size: 36,
          color: isRequired
              ? theme.colorScheme.error
              : theme.colorScheme.primary,
        ),
        title: Text(
          isRequired ? 'Update Required' : 'Update Available',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Installed: v${info.currentVersion} (build ${info.currentBuild})\n'
                'Latest: v${info.latestVersion} (build ${info.latestBuild})',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isRequired
                  ? 'A mandatory update is required to keep TerraPlan up to date with your latest inputs and features.'
                  : 'A newer version of TerraPlan is ready with new updates.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            if (info.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                info.releaseNotes,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          if (!isRequired)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Later'),
            ),
          if (!kIsWeb)
            OutlinedButton.icon(
              onPressed: () => _openUrl(context, info.webAppUrl),
              icon: const Icon(Icons.public_rounded, size: 18),
              label: const Text('Open Web App'),
            ),
          FilledButton.icon(
            onPressed: () => _openUrl(context, primaryUrl),
            icon: Icon(
              kIsWeb ? Icons.refresh_rounded : Icons.download_rounded,
              size: 18,
            ),
            label: Text(kIsWeb ? 'Reload Web App' : 'Download APK Update'),
          ),
        ],
      ),
    );
  }
}
