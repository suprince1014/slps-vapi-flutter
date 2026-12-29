import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/app_version_service.dart';
import '../theme/app_theme.dart';
import 'glass_toast.dart';

/// Compact in-app banner displayed when the installed app version is behind the
/// published Play Store / App Store version. Hidden automatically when up to date.
class AppUpdateBanner extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const AppUpdateBanner({
    super.key,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppVersionService.instance,
      builder: (context, _) {
        final service = AppVersionService.instance;
        final info = service.latestInfo;
        if (!service.shouldShowBanner || info == null) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: margin,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppTheme.isDark
                    ? const [Color(0xFF121B2B), Color(0xFF16243A)]
                    : const [Color(0xFFE8F1FC), Color(0xFFD9E9FA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.primaryBlue.withValues(alpha: 0.35),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.ink.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    color: AppTheme.primaryBlue,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'New Update Available (v${info.latestVersion})',
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (info.releaseNotes.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          info.releaseNotes,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final opened = await service.openStoreForUpdate();
                    if (!opened && context.mounted) {
                      showGlassAlert(
                        context,
                        'Store link not configured yet.',
                        isError: true,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Update',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!info.forceUpdate) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Dismiss',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppTheme.muted,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: service.dismissBanner,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
