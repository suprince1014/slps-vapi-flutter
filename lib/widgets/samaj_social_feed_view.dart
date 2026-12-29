import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/dashboard_models.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/launch_utils.dart';
import '../utils/responsive.dart';
import 'glass_card.dart';

/// Displays official Facebook Page & Instagram Business posts synced from the
/// Samaj backend, with direct "Open on Instagram / Facebook" links.
class SamajSocialFeedView extends StatefulWidget {
  const SamajSocialFeedView({super.key});

  @override
  State<SamajSocialFeedView> createState() => _SamajSocialFeedViewState();
}

class _SamajSocialFeedViewState extends State<SamajSocialFeedView>
    with WidgetsBindingObserver {
  static const int _pageSize = 10;
  final ScrollController _scrollController = ScrollController();
  SocialPlatform? _filter;
  bool _isRefreshing = false;
  int _visibleCount = _pageSize;
  Timer? _livePollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _refresh();
    _livePollTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refresh(silent: true),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _livePollTimer?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260) {
      setState(() => _visibleCount += _pageSize);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh(silent: true);
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_isRefreshing) return;
    if (!silent) {
      setState(() => _isRefreshing = true);
    }
    try {
      await Repository.instance.syncSocialFeedFromBackend();
    } finally {
      if (mounted && !silent) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = AppResponsive.pagePadding(context);

    return ListenableBuilder(
      listenable: Repository.instance,
      builder: (context, _) {
        final repo = Repository.instance;
        final allPosts = repo.socialPosts;
        final posts = _filter == null
            ? allPosts
            : allPosts.where((p) => p.platform == _filter).toList();
        final igHandle = repo.socialIgHandle.trim().isNotEmpty
            ? repo.socialIgHandle.trim()
            : 'slpsvapi.2007';
        final fbUrl = repo.socialFbPageUrl.trim();

        final visiblePosts = posts.length <= _visibleCount
            ? posts
            : posts.sublist(0, _visibleCount);
        final hasMore = posts.length > visiblePosts.length;
        final itemCount = 1 + (posts.isEmpty ? 1 : visiblePosts.length + (hasMore ? 1 : 0));

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.builder(
            controller: _scrollController,
            cacheExtent: 600,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              pad,
              16,
              pad,
              AppResponsive.scrollBottomPadding(context, extra: 30),
            ),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GlassCard(
                    padding: EdgeInsets.all(AppResponsive.cardPadding(context)),
                    borderRadius: 16,
                    colorSpec: AppTheme.cardSpecAt(0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.blueTint,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppTheme.secondarySlateBorder,
                                ),
                              ),
                              child: Icon(
                                Icons.public_rounded,
                                color: AppTheme.primaryBlue,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Samaj Social Feed',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  Text(
                                    'Official updates from Instagram & Facebook',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _FollowPill(
                              label: '@$igHandle',
                              icon: Icons.camera_alt_outlined,
                              color: const Color(0xFFE1306C),
                              onTap: () => launchExternalSocialUrl(
                                context,
                                'https://instagram.com/$igHandle',
                                label: 'Instagram',
                              ),
                            ),
                            if (fbUrl.isNotEmpty)
                              _FollowPill(
                                label: 'Facebook Page',
                                icon: Icons.facebook_rounded,
                                color: const Color(0xFF1877F2),
                                onTap: () => launchExternalSocialUrl(
                                  context,
                                  fbUrl,
                                  label: 'Facebook',
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _GlassSocialFilterBar(
                          selected: _filter,
                          totalCount: allPosts.length,
                          onChanged: (next) => setState(() {
                            _filter = next;
                            _visibleCount = _pageSize;
                          }),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (posts.isEmpty) {
                return GlassCard(
                  padding: const EdgeInsets.symmetric(
                    vertical: 34,
                    horizontal: 20,
                  ),
                  borderRadius: 16,
                  colorSpec: AppTheme.cardSpecAt(1),
                  child: Column(
                    children: [
                      Icon(
                        Icons.photo_library_outlined,
                        size: 36,
                        color: AppTheme.primaryBlue,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _isRefreshing
                            ? 'Loading social posts...'
                            : 'No social posts synced yet',
                        style: GoogleFonts.dmSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Once Admins connect the official Facebook Page & Instagram account, posts will appear here automatically.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                );
              }

              final postIndex = index - 1;
              if (postIndex >= visiblePosts.length) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                );
              }

              final post = visiblePosts[postIndex];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: RepaintBoundary(
                  child: _SocialPostCard(
                    post: post,
                    colorSpec: AppTheme.cardSpecAt((postIndex % 4) + 1),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _GlassSocialFilterBar extends StatelessWidget {
  final SocialPlatform? selected;
  final int totalCount;
  final ValueChanged<SocialPlatform?> onChanged;

  const _GlassSocialFilterBar({
    required this.selected,
    required this.totalCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = AppResponsive.isCompactPhone(context);
    final fontSize = isCompact ? 11.5 : 12.5;

    Widget buildItem({
      required String label,
      required bool isSelected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.primaryBlue.withValues(alpha: 0.90)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.dmSans(
                  fontSize: fontSize,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? Colors.white : AppTheme.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.isDark
            ? AppTheme.surfaceAlt
            : Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppTheme.isDark
              ? AppTheme.line
              : Colors.white.withValues(alpha: 0.85),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.ink.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          buildItem(
            label: 'All ($totalCount)',
            isSelected: selected == null,
            onTap: () => onChanged(null),
          ),
          buildItem(
            label: 'Instagram',
            isSelected: selected == SocialPlatform.instagram,
            onTap: () => onChanged(SocialPlatform.instagram),
          ),
          buildItem(
            label: 'Facebook',
            isSelected: selected == SocialPlatform.facebook,
            onTap: () => onChanged(SocialPlatform.facebook),
          ),
        ],
      ),
    );
  }
}

class _FollowPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _FollowPill({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialPostCard extends StatelessWidget {
  final SocialPost post;
  final CardColorSpec colorSpec;

  const _SocialPostCard({
    required this.post,
    required this.colorSpec,
  });

  static String _formatDdMmYyyy(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final dt = DateTime.tryParse(trimmed)?.toLocal();
    if (dt != null) {
      String two(int n) => n.toString().padLeft(2, '0');
      return '${two(dt.day)}-${two(dt.month)}-${dt.year}';
    }
    final datePart = trimmed.split('T').first.split(' ').first;
    final parts = datePart.split('-');
    if (parts.length == 3 && parts[0].length == 4) {
      return '${parts[2]}-${parts[1]}-${parts[0]}';
    }
    return datePart;
  }

  @override
  Widget build(BuildContext context) {
    final isIg = post.platform == SocialPlatform.instagram;
    final accent = isIg ? const Color(0xFFE1306C) : const Color(0xFF1877F2);
    final platformLabel = isIg ? 'Instagram' : 'Facebook';
    final platformIcon =
        isIg ? Icons.camera_alt_outlined : Icons.facebook_rounded;
    final formattedDate = _formatDdMmYyyy(post.createdAt);

    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 16,
      colorSpec: colorSpec,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                Icon(platformIcon, size: 18, color: accent),
                const SizedBox(width: 6),
                Text(
                  platformLabel,
                  style: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const Spacer(),
                if (formattedDate.isNotEmpty)
                  Text(
                    formattedDate,
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (post.mediaUrl.trim().isNotEmpty)
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Image.network(
                post.mediaUrl.trim(),
                fit: BoxFit.cover,
                cacheWidth: 900,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    color: AppTheme.surfaceAlt,
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  );
                },
                errorBuilder: (_, _, _) => Container(
                  color: AppTheme.surfaceAlt,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppTheme.muted,
                  ),
                ),
              ),
            ),
          if (post.caption.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Text(
                post.caption.trim(),
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  fontSize: 13.5,
                  height: 1.4,
                  color: AppTheme.ink,
                ),
              ),
            ),
          if (post.permalinkUrl.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => launchExternalSocialUrl(
                    context,
                    post.permalinkUrl,
                    label: platformLabel,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: Text('View on $platformLabel'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
