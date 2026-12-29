import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';

import '../models/dashboard_models.dart';
import '../theme/app_theme.dart';
import '../utils/launch_utils.dart';
import '../utils/responsive.dart';
import 'blurred_dialog.dart';

/// Responsive advertisement carousel ("Ads Box") displayed below the navbar and
/// above the member hero card on the Member and Family Member dashboard.
///
/// Supports 3–5+ sequential ads with infinite continuous right-swiping:
/// - Image ads stay on screen for 3 seconds before advancing.
/// - Video ads auto-play muted by default and advance after 10 seconds (safety cap).
class AdsBox extends StatefulWidget {
  final List<AdItem> ads;
  final EdgeInsetsGeometry margin;

  const AdsBox({
    super.key,
    required this.ads,
    this.margin = EdgeInsets.zero,
  });

  @override
  State<AdsBox> createState() => _AdsBoxState();
}

class _AdsBoxState extends State<AdsBox> with WidgetsBindingObserver {
  static const int _virtualLoopMultiplier = 1000;

  late PageController _pageController;
  Timer? _advanceTimer;
  int _virtualIndex = 0;

  VideoPlayerController? _videoController;
  String? _activeVideoUrl;
  bool _videoReady = false;
  bool _videoFailed = false;

  int get _currentIndex =>
      widget.ads.isEmpty ? 0 : _virtualIndex % widget.ads.length;

  int _initialPageFor(int count) =>
      count > 1 ? count * _virtualLoopMultiplier : 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _virtualIndex = _initialPageFor(widget.ads.length);
    _pageController = PageController(initialPage: _virtualIndex);
    _activateCurrentSlide();
  }

  static final Map<String, Uint8List> _decodedImageCache =
      <String, Uint8List>{};

  static Uint8List? _decodeDataUriCached(String url) {
    final cached = _decodedImageCache[url];
    if (cached != null) return cached;
    try {
      final bytes = UriData.parse(url).contentAsBytes();
      if (_decodedImageCache.length >= 40) {
        _decodedImageCache.remove(_decodedImageCache.keys.first);
      }
      _decodedImageCache[url] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  void didUpdateWidget(covariant AdsBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ads.isEmpty) {
      _advanceTimer?.cancel();
      _disposeVideo();
      return;
    }
    if (oldWidget.ads.length != widget.ads.length) {
      _virtualIndex = _initialPageFor(widget.ads.length);
      _pageController.dispose();
      _pageController = PageController(initialPage: _virtualIndex);
      _activateCurrentSlide();
      return;
    }
    var changed = false;
    for (var i = 0; i < widget.ads.length; i++) {
      final a = oldWidget.ads[i];
      final b = widget.ads[i];
      if (a.id != b.id ||
          a.mediaUrl != b.mediaUrl ||
          a.mediaType != b.mediaType ||
          a.title != b.title ||
          a.subtitle != b.subtitle ||
          a.sponsorName != b.sponsorName ||
          a.instagramUrl != b.instagramUrl ||
          a.facebookUrl != b.facebookUrl ||
          a.durationSeconds != b.durationSeconds) {
        changed = true;
        break;
      }
    }
    if (changed) {
      _activateCurrentSlide();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _advanceTimer?.cancel();
      _videoController?.pause();
    } else if (state == AppLifecycleState.resumed) {
      _videoController?.play();
      _scheduleNextAdvance();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _advanceTimer?.cancel();
    _disposeVideo();
    _pageController.dispose();
    super.dispose();
  }

  void _activateCurrentSlide() {
    _advanceTimer?.cancel();
    if (widget.ads.isEmpty) return;

    final currentAd = widget.ads[_currentIndex];
    if (currentAd.mediaType == AdMediaType.video &&
        currentAd.mediaUrl.trim().isNotEmpty) {
      _initVideoForAd(currentAd);
    } else {
      _disposeVideo();
    }
    _scheduleNextAdvance();
  }

  void _scheduleNextAdvance() {
    _advanceTimer?.cancel();
    if (widget.ads.length <= 1) return;

    final currentAd = widget.ads[_currentIndex];
    final seconds = currentAd.effectiveDurationSeconds;
    _advanceTimer = Timer(Duration(seconds: seconds), () {
      if (!mounted || widget.ads.length <= 1) return;
      if (_pageController.hasClients) {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  Future<void> _initVideoForAd(AdItem ad) async {
    final url = ad.mediaUrl.trim();
    if (_activeVideoUrl == url && _videoController != null) {
      await _videoController!.setVolume(0.0);
      await _videoController!.play();
      return;
    }

    _disposeVideo();
    _activeVideoUrl = url;
    _videoReady = false;
    _videoFailed = false;

    try {
      final isNetwork =
          url.startsWith('http://') ||
          url.startsWith('https://') ||
          url.startsWith('data:');
      final isAsset = url.startsWith('assets/');
      final VideoPlayerController controller;
      if (isNetwork) {
        controller = VideoPlayerController.networkUrl(Uri.parse(url));
      } else if (isAsset || kIsWeb) {
        controller = VideoPlayerController.asset(url);
      } else {
        controller = VideoPlayerController.file(File(url));
      }

      _videoController = controller;
      await controller.initialize();
      if (!mounted || _videoController != controller) {
        await controller.dispose();
        return;
      }
      await controller.setVolume(0.0);
      await controller.setLooping(true);
      await controller.play();
      if (mounted) {
        setState(() {
          _videoReady = true;
          _videoFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _videoReady = false;
          _videoFailed = true;
        });
      }
    }
  }

  void _disposeVideo() {
    final old = _videoController;
    _videoController = null;
    _activeVideoUrl = null;
    _videoReady = false;
    _videoFailed = false;
    old?.dispose();
  }

  double _responsiveHeight(BuildContext context, double maxWidth) {
    if (AppResponsive.isCompactPhone(context)) {
      return 206;
    }
    if (AppResponsive.isTabletOrFoldable(context)) {
      return (maxWidth * 0.42).clamp(260.0, 320.0);
    }
    return (maxWidth * 0.62).clamp(220.0, 260.0);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ads.isEmpty) return const SizedBox.shrink();

    final totalAds = widget.ads.length;

    return Padding(
      padding: widget.margin,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxHeight = _responsiveHeight(context, constraints.maxWidth);
          return Container(
            height: boxHeight,
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite.withValues(alpha: 0.50),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.72),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.ink.withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: PageView.builder(
              controller: _pageController,
              itemCount: totalAds > 1 ? null : 1,
              onPageChanged: (virtualPage) {
                setState(() => _virtualIndex = virtualPage);
                _activateCurrentSlide();
              },
              itemBuilder: (context, virtualPage) {
                final realIndex = virtualPage % totalAds;
                final ad = widget.ads[realIndex];
                return AnimatedBuilder(
                  animation: _pageController,
                  builder: (context, child) {
                    double value = 1.0;
                    if (_pageController.position.haveDimensions) {
                      final page =
                          _pageController.page ?? _virtualIndex.toDouble();
                      final diff = (page - virtualPage).abs();
                      value = (1.0 - diff * 0.14).clamp(0.86, 1.0);
                    }
                    return Transform.scale(
                      scale: Curves.easeOut.transform(value),
                      child: Opacity(
                        opacity: value.clamp(0.7, 1.0),
                        child: child,
                      ),
                    );
                  },
                  child: _buildSlide(context, ad, realIndex),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildSlide(BuildContext context, AdItem ad, int index) {
    final hasMedia = ad.mediaUrl.trim().isNotEmpty;
    final hasIg = ad.instagramUrl.trim().isNotEmpty;
    final hasFb = ad.facebookUrl.trim().isNotEmpty;
    final hasTitle = ad.title.trim().isNotEmpty;
    final hasSubtitle = ad.subtitle.trim().isNotEmpty;
    final hasBottomOverlay = hasTitle || hasSubtitle || hasIg || hasFb;
    final isCurrentVideo =
        ad.mediaType == AdMediaType.video &&
        index == _currentIndex &&
        hasMedia &&
        _videoReady &&
        !_videoFailed &&
        _videoController != null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openAdDetailDialog(context, ad, index),
      child: Stack(
        fit: StackFit.expand,
        children: [
        if (isCurrentVideo)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _videoController!.value.size.width,
              height: _videoController!.value.size.height,
              child: VideoPlayer(_videoController!),
            ),
          )
        else if (ad.mediaType == AdMediaType.image && hasMedia)
          _buildImageMedia(ad, index)
        else
          _buildPlaceholderVisual(context, ad, index),
        if (ad.sponsorName.trim().isNotEmpty)
          Positioned(
            top: 10,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.48),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 0.8,
                ),
              ),
              child: Text(
                ad.sponsorName.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
            ),
          ),
        if (hasBottomOverlay) ...[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 112,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    hasMedia
                        ? AppTheme.ink.withValues(alpha: 0.72)
                        : AppTheme.ink.withValues(alpha: 0.14),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasTitle)
                  Text(
                    ad.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                      fontSize: AppResponsive.isCompactPhone(context) ? 15 : 17,
                      fontWeight: FontWeight.w700,
                      color: hasMedia
                          ? Colors.white.withValues(alpha: 0.94)
                          : AppTheme.ink.withValues(alpha: 0.85),
                    ),
                  ),
                if (hasSubtitle) ...[
                  const SizedBox(height: 2),
                  Text(
                    ad.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: hasMedia
                          ? Colors.white.withValues(alpha: 0.84)
                          : AppTheme.muted,
                    ),
                  ),
                ],
                if (hasIg || hasFb) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (hasIg)
                        _SocialActionButton(
                          label: 'Instagram',
                          icon: Icons.camera_alt_outlined,
                          backgroundColor: const Color(0xFFE1306C),
                          onTap: () => launchExternalSocialUrl(
                            context,
                            ad.instagramUrl,
                            label: 'Instagram',
                          ),
                        ),
                      if (hasFb)
                        _SocialActionButton(
                          label: 'Facebook',
                          icon: Icons.facebook_rounded,
                          backgroundColor: const Color(0xFF1877F2),
                          onTap: () => launchExternalSocialUrl(
                            context,
                            ad.facebookUrl,
                            label: 'Facebook',
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    ),
    );
  }

  void _openAdDetailDialog(BuildContext context, AdItem ad, int index) {
    final hasMedia = ad.mediaUrl.trim().isNotEmpty;
    final hasIg = ad.instagramUrl.trim().isNotEmpty;
    final hasFb = ad.facebookUrl.trim().isNotEmpty;
    final hasAction = ad.actionUrl.trim().isNotEmpty;

    showBlurredDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: AppTheme.surfaceWhite,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 440),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 220,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (ad.mediaType == AdMediaType.image && hasMedia)
                          _buildImageMedia(ad, index)
                        else
                          _buildPlaceholderVisual(ctx, ad, index),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: const CircleBorder(),
                            child: IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (ad.sponsorName.trim().isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.blueTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              ad.sponsorName.trim(),
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primaryBlue,
                              ),
                            ),
                          ),
                        if (ad.title.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            ad.title.trim(),
                            style: GoogleFonts.dmSans(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                        if (ad.subtitle.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            ad.subtitle.trim(),
                            style: GoogleFonts.dmSans(
                              fontSize: 13.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                        if (hasIg || hasFb || hasAction) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (hasIg)
                                _SocialActionButton(
                                  label: 'Open Instagram',
                                  icon: Icons.camera_alt_outlined,
                                  backgroundColor: const Color(0xFFE1306C),
                                  onTap: () => launchExternalSocialUrl(
                                    ctx,
                                    ad.instagramUrl,
                                    label: 'Instagram',
                                  ),
                                ),
                              if (hasFb)
                                _SocialActionButton(
                                  label: 'Open Facebook',
                                  icon: Icons.facebook_rounded,
                                  backgroundColor: const Color(0xFF1877F2),
                                  onTap: () => launchExternalSocialUrl(
                                    ctx,
                                    ad.facebookUrl,
                                    label: 'Facebook',
                                  ),
                                ),
                              if (hasAction)
                                _SocialActionButton(
                                  label: ad.ctaLabel.trim().isNotEmpty
                                      ? ad.ctaLabel.trim()
                                      : 'Visit Link',
                                  icon: Icons.open_in_new_rounded,
                                  backgroundColor: AppTheme.primaryBlue,
                                  onTap: () => launchExternalSocialUrl(
                                    ctx,
                                    ad.actionUrl,
                                    label: 'link',
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildImageMedia(AdItem ad, int index) {
    final url = ad.mediaUrl.trim();
    if (url.startsWith('data:image/')) {
      final bytes = _decodeDataUriCached(url);
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          cacheWidth: 960,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _buildPlaceholderVisual(context, ad, index),
        );
      }
      return _buildPlaceholderVisual(context, ad, index);
    }
    final isNetwork = url.startsWith('http://') || url.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: 960,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildPlaceholderVisual(context, ad, index),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            color: AppTheme.surfaceAlt,
            alignment: Alignment.center,
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.greenDark,
              ),
            ),
          );
        },
      );
    }
    if (url.startsWith('assets/') || kIsWeb) {
      return Image.asset(
        url,
        fit: BoxFit.cover,
        cacheWidth: 960,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildPlaceholderVisual(context, ad, index),
      );
    }
    return Image.file(
      File(url),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _buildPlaceholderVisual(context, ad, index),
    );
  }

  Widget _buildPlaceholderVisual(BuildContext context, AdItem ad, int index) {
    final palettes = <List<Color>>[
      [const Color(0xFFF3EFE6), const Color(0xFFE4DDD0)],
      [const Color(0xFFEEF2ED), const Color(0xFFD8E4D7)],
      [const Color(0xFFFBF0EA), const Color(0xFFF0DDD2)],
      [const Color(0xFFFDF8ED), const Color(0xFFF2E5C8)],
    ];
    final colors = palettes[index % palettes.length];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        ad.mediaType == AdMediaType.video
            ? Icons.play_circle_outline_rounded
            : Icons.image_outlined,
        size: 52,
        color: AppTheme.greenDark.withValues(alpha: 0.28),
      ),
    );
  }
}

class _SocialActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final VoidCallback onTap;

  const _SocialActionButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(999),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                label,
                style: GoogleFonts.dmSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
