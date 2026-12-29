import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/dashboard_models.dart';
import '../services/media_picker_service.dart';
import '../services/permission_service.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'glass_card.dart';
import 'glass_toast.dart';
import 'profile_photo_picker_dialog.dart';

/// Freshly designed Ads Upload Studio for Admin and Chief Admin dashboards.
///
/// Uploaded ads are published immediately to Member and Family Member
/// dashboards without any on/off toggle switches.
class AdsUploadSection extends StatefulWidget {
  const AdsUploadSection({super.key});

  @override
  State<AdsUploadSection> createState() => _AdsUploadSectionState();
}

class _AdsUploadSectionState extends State<AdsUploadSection> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _subtitleCtrl = TextEditingController();
  final TextEditingController _sponsorCtrl = TextEditingController();
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _instagramCtrl = TextEditingController();
  final TextEditingController _facebookCtrl = TextEditingController();

  AdMediaType _mediaType = AdMediaType.image;
  String _mediaSource = '';
  String _selectedFileName = '';
  int _durationSeconds = 3;
  bool _isPicking = false;
  bool _isSubmitting = false;

  static final Map<String, Uint8List> _decodedImageCache =
      <String, Uint8List>{};

  @override
  void initState() {
    super.initState();
    Repository.instance.syncAdsFromBackend();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _sponsorCtrl.dispose();
    _urlCtrl.dispose();
    _instagramCtrl.dispose();
    _facebookCtrl.dispose();
    super.dispose();
  }

  static String _normalizeSocialUrl(String raw, {required bool isInstagram}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('@')) {
      final handle = trimmed.substring(1).trim();
      if (handle.isEmpty) return '';
      return isInstagram
          ? 'https://instagram.com/$handle'
          : 'https://facebook.com/$handle';
    }
    if (trimmed.contains('.')) {
      return 'https://$trimmed';
    }
    return isInstagram
        ? 'https://instagram.com/$trimmed'
        : 'https://facebook.com/$trimmed';
  }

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

  Future<void> _pickMediaFile() async {
    if (_isPicking) return;
    if (_mediaType == AdMediaType.image) {
      final edited = await pickAndEditBannerImage(
        context,
        currentImage: _mediaSource,
        title: 'Crop & Edit Ad Image',
        initialAspectRatio: 16 / 9,
      );
      if (!mounted || edited == null || edited.isEmpty) return;
      setState(() {
        _mediaSource = edited;
        _selectedFileName = 'Cropped HD Ad Image';
        _urlCtrl.clear();
      });
      return;
    }
    if (!await AppPermissionService.ensureFilesPermission(context)) return;
    if (!mounted) return;
    setState(() => _isPicking = true);
    try {
      final result = await FilePicker.pickFiles(
        type: _mediaType == AdMediaType.video
            ? FileType.video
            : FileType.image,
      );

      if (!mounted) return;

      if (result.isEmpty) {
        if (_mediaType == AdMediaType.image && !kIsWeb) {
          final fallbackUri = await MediaPickerService.pickImageAsDataUri();
          if (!mounted) return;
          if (fallbackUri != null && fallbackUri.isNotEmpty) {
            setState(() {
              _mediaSource = fallbackUri;
              _selectedFileName = 'Selected image';
              _urlCtrl.clear();
              _isPicking = false;
            });
            return;
          }
        }
        setState(() => _isPicking = false);
        return;
      }

      final file = result.single;
      final ext = (file.extension ??
              (_mediaType == AdMediaType.video ? 'mp4' : 'png'))
          .toLowerCase();

      String resolved = '';
      if (_mediaType == AdMediaType.image) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) {
          final mime = ext == 'jpg' ? 'jpeg' : ext;
          resolved = 'data:image/$mime;base64,${base64Encode(bytes)}';
        } else if (file.path != null && file.path!.isNotEmpty) {
          resolved = file.path!;
        }
      } else {
        if (kIsWeb) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            resolved = 'data:video/$ext;base64,${base64Encode(bytes)}';
          }
        } else if (file.path != null && file.path!.isNotEmpty) {
          resolved = file.path!;
        }
      }

      if (!mounted) return;
      setState(() {
        _isPicking = false;
        if (resolved.isNotEmpty) {
          _mediaSource = resolved;
          _selectedFileName = file.name;
          _urlCtrl.clear();
        }
      });

      if (resolved.isEmpty && mounted) {
        showGlassAlert(
          context,
          'Could not read the selected file. Please try another file or paste a URL.',
          isError: true,
        );
      }
    } catch (_) {
      if (_mediaType == AdMediaType.image && !kIsWeb) {
        final fallbackUri = await MediaPickerService.pickImageAsDataUri();
        if (fallbackUri != null && fallbackUri.isNotEmpty && mounted) {
          setState(() {
            _isPicking = false;
            _mediaSource = fallbackUri;
            _selectedFileName = 'Selected image';
            _urlCtrl.clear();
          });
          return;
        }
      }
      if (mounted) {
        setState(() => _isPicking = false);
        showGlassAlert(
          context,
          'Unable to open file picker. You can also paste an https:// URL.',
          isError: true,
        );
      }
    }
  }

  void _clearDraft() {
    FocusScope.of(context).unfocus();
    setState(() {
      _titleCtrl.clear();
      _subtitleCtrl.clear();
      _sponsorCtrl.clear();
      _urlCtrl.clear();
      _instagramCtrl.clear();
      _facebookCtrl.clear();
      _mediaSource = '';
      _selectedFileName = '';
      _mediaType = AdMediaType.image;
      _durationSeconds = 3;
    });
  }

  Future<void> _publishAd() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    if (!Repository.instance.isUserAdmin) {
      showGlassAlert(
        context,
        'Only Admin or Chief Admin can post advertisements.',
        isError: true,
      );
      return;
    }

    final title = _titleCtrl.text.trim();
    final subtitle = _subtitleCtrl.text.trim();
    final sponsorName = _sponsorCtrl.text.trim().isNotEmpty
        ? _sponsorCtrl.text.trim()
        : 'Sponsored';
    final instagramUrl = _normalizeSocialUrl(
      _instagramCtrl.text,
      isInstagram: true,
    );
    final facebookUrl = _normalizeSocialUrl(
      _facebookCtrl.text,
      isInstagram: false,
    );
    final typedUrl = _urlCtrl.text.trim();
    final resolvedMedia =
        _mediaSource.trim().isNotEmpty ? _mediaSource.trim() : typedUrl;

    if (resolvedMedia.isEmpty) {
      showGlassAlert(
        context,
        'Please upload an image/video or paste a valid https:// URL.',
        isError: true,
      );
      return;
    }

    if (typedUrl.isNotEmpty &&
        _mediaSource == typedUrl &&
        !typedUrl.startsWith('http://') &&
        !typedUrl.startsWith('https://')) {
      showGlassAlert(
        context,
        'Direct URLs must start with http:// or https://',
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final future = Repository.instance.addAd(
        AdItem(
          id: 'AD-${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          subtitle: subtitle,
          sponsorName: sponsorName,
          mediaType: _mediaType,
          mediaUrl: resolvedMedia,
          instagramUrl: instagramUrl,
          facebookUrl: facebookUrl,
          isActive: true,
          durationSeconds: _durationSeconds,
        ),
      );
      _clearDraft();
      final res = await future;
      if (!mounted) return;
      if (res['success'] == true) {
        showGlassAlert(context, 'Advertisement uploaded and synced live!');
      } else {
        showGlassAlert(
          context,
          res['message']?.toString() ?? 'Saved locally; sync pending.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Repository.instance,
      builder: (context, _) {
        if (!Repository.instance.isUserAdmin) {
          return GlassCard(
            padding: EdgeInsets.all(AppResponsive.cardPadding(context)),
            borderRadius: 16,
            colorSpec: AppTheme.cardSpecAt(0),
            child: Row(
              children: [
                Icon(Icons.lock_outline_rounded, color: AppTheme.danger, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Admin Access Required',
                        style: GoogleFonts.dmSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Only Admins and Chief Admins can post or customize advertisements.',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        final ads = Repository.instance.ads;
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 880;
            final uploadPanel = _buildUploadPanel(context);
            final galleryPanel = _buildPublishedGallery(context, ads);

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 390, child: uploadPanel),
                  const SizedBox(width: 18),
                  Expanded(child: galleryPanel),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                uploadPanel,
                const SizedBox(height: 18),
                galleryPanel,
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildUploadPanel(BuildContext context) {
    final hasMedia = _mediaSource.trim().isNotEmpty;
    final pad = AppResponsive.cardPadding(context);

    return GlassCard(
      padding: EdgeInsets.all(pad),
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
                  border: Border.all(color: AppTheme.secondarySlateBorder),
                ),
                child: Icon(
                  Icons.cloud_upload_outlined,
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
                      'Upload Advertisement',
                      style: GoogleFonts.dmSans(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Images rotate every 3s • Muted videos play up to 10s',
                      style: GoogleFonts.dmSans(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Format selector chips (no toggle switch)
          Text(
            'Ad Format',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _FormatOptionCard(
                  selected: _mediaType == AdMediaType.image,
                  icon: Icons.image_outlined,
                  title: 'Image Banner',
                  subtitle: '3s display',
                  onTap: () {
                    if (_mediaType != AdMediaType.image) {
                      setState(() {
                        _mediaType = AdMediaType.image;
                        _mediaSource = '';
                        _selectedFileName = '';
                        _durationSeconds = 3;
                        _urlCtrl.clear();
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FormatOptionCard(
                  selected: _mediaType == AdMediaType.video,
                  icon: Icons.videocam_outlined,
                  title: 'Video Clip',
                  subtitle: '10s muted',
                  onTap: () {
                    if (_mediaType != AdMediaType.video) {
                      setState(() {
                        _mediaType = AdMediaType.video;
                        _mediaSource = '';
                        _selectedFileName = '';
                        _durationSeconds = 10;
                        _urlCtrl.clear();
                      });
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Media Dropzone & Live Preview
          Text(
            _mediaType == AdMediaType.video ? 'Video File' : 'Banner Image',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _isPicking ? null : _pickMediaFile,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: hasMedia
                    ? AppTheme.blueTint.withValues(alpha: 0.7)
                    : Colors.white.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasMedia ? AppTheme.primaryBlue : AppTheme.line,
                  width: hasMedia ? 1.4 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasMedia
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 140,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildMediaPreview(
                                _mediaSource,
                                _mediaType,
                                AppTheme.cardSpecAt(0),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Material(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(999),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () {
                                      setState(() {
                                        _mediaSource = '';
                                        _selectedFileName = '';
                                        _urlCtrl.clear();
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 16,
                                color: AppTheme.primaryBlue,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _selectedFileName.isNotEmpty
                                      ? _selectedFileName
                                      : 'Media ready to publish',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.ink,
                                  ),
                                ),
                              ),
                              Text(
                                'Replace',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 22,
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.blueTint,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _isPicking
                                  ? Icons.hourglass_top_rounded
                                  : (_mediaType == AdMediaType.video
                                      ? Icons.video_call_outlined
                                      : Icons.add_photo_alternate_outlined),
                              size: 26,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _isPicking
                                ? 'Opening file picker...'
                                : (_mediaType == AdMediaType.video
                                    ? 'Tap to choose a video file'
                                    : 'Tap to choose an image file'),
                            style: GoogleFonts.dmSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _mediaType == AdMediaType.video
                                ? 'MP4 or MOV • Plays muted automatically'
                                : 'JPG, PNG, or WEBP • Crisp banner fit',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),

          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            onChanged: (val) {
              final trimmed = val.trim();
              setState(() {
                if (trimmed.isNotEmpty) {
                  _mediaSource = trimmed;
                  _selectedFileName = trimmed.split('/').last.split('?').first;
                } else if (_mediaSource.startsWith('http://') ||
                    _mediaSource.startsWith('https://')) {
                  _mediaSource = '';
                  _selectedFileName = '';
                }
              });
            },
            decoration: InputDecoration(
              hintText: 'Or paste direct https:// media URL',
              prefixIcon: const Icon(Icons.link_rounded, size: 18),
              suffixIcon: _urlCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear URL',
                      icon: const Icon(Icons.close_rounded, size: 17),
                      onPressed: () {
                        setState(() {
                          _urlCtrl.clear();
                          if (_mediaSource.startsWith('http://') ||
                              _mediaSource.startsWith('https://')) {
                            _mediaSource = '';
                            _selectedFileName = '';
                          }
                        });
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),

          Text(
            'Caption / Title (optional)',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _titleCtrl,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'e.g. Samaj Annual Gathering 2026',
              prefixIcon: Icon(Icons.title_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Sponsor / Business Name (optional)',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _sponsorCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g. Patel Jewellers (defaults to Sponsored)',
              prefixIcon: Icon(Icons.storefront_outlined, size: 18),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Offer / Subtitle (optional)',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _subtitleCtrl,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'e.g. Exclusive 15% off for Samaj Members',
              prefixIcon: Icon(Icons.local_offer_outlined, size: 18),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Social Media Links (optional)',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _instagramCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'Instagram URL or @handle',
              prefixIcon: Icon(Icons.camera_alt_outlined, size: 18),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _facebookCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'Facebook Page / Post URL',
              prefixIcon: Icon(Icons.facebook_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Display Duration',
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            initialValue: _durationSeconds,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.timer_outlined, size: 18),
            ),
            items: const [3, 5, 8, 10]
                .map(
                  (sec) => DropdownMenuItem<int>(
                    value: sec,
                    child: Text('$sec seconds'),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _durationSeconds = val);
              }
            },
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              if (_titleCtrl.text.isNotEmpty ||
                  _subtitleCtrl.text.isNotEmpty ||
                  _sponsorCtrl.text.isNotEmpty ||
                  _instagramCtrl.text.isNotEmpty ||
                  _facebookCtrl.text.isNotEmpty ||
                  hasMedia) ...[
                OutlinedButton(
                  onPressed: _isSubmitting ? null : _clearDraft,
                  child: const Text('Reset'),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_isPicking || _isSubmitting) ? null : _publishAd,
                  icon: const Icon(Icons.publish_rounded, size: 18),
                  label: Text(
                    _isSubmitting ? 'Publishing...' : 'Upload & Publish Ad',
                    style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedGallery(BuildContext context, List<AdItem> ads) {
    final pad = AppResponsive.cardPadding(context);

    return GlassCard(
      padding: EdgeInsets.all(pad),
      borderRadius: 16,
      colorSpec: AppTheme.cardSpecAt(1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.blueTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.secondarySlateBorder),
                ),
                child: Icon(
                  Icons.collections_outlined,
                  color: AppTheme.primaryBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Published Ads',
                      style: GoogleFonts.dmSans(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'All uploaded ads rotate automatically on Member dashboards',
                      style: GoogleFonts.dmSans(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.blueTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.secondarySlateBorder),
                ),
                child: Text(
                  '${ads.length} Active',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (ads.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.line),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.campaign_outlined,
                    size: 32,
                    color: AppTheme.primaryBlue,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No ads uploaded yet',
                    style: GoogleFonts.dmSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Upload an image or video in the panel to show it live to members.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 560;
                if (!twoCols) {
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: ads.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => _PublishedAdCard(
                      ad: ads[index],
                      colorSpec: AppTheme.cardSpecAt(index + 2),
                      onEdit: () => _openEditDialog(context, ads[index]),
                      onDelete: () => _confirmDelete(context, ads[index]),
                    ),
                  );
                }

                final rows = <Widget>[];
                for (var i = 0; i < ads.length; i += 2) {
                  final first = ads[i];
                  final second = i + 1 < ads.length ? ads[i + 1] : null;
                  rows.add(
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PublishedAdCard(
                            ad: first,
                            colorSpec: AppTheme.cardSpecAt(i + 2),
                            onEdit: () => _openEditDialog(context, first),
                            onDelete: () => _confirmDelete(context, first),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: second != null
                              ? _PublishedAdCard(
                                  ad: second,
                                  colorSpec: AppTheme.cardSpecAt(i + 3),
                                  onEdit: () =>
                                      _openEditDialog(context, second),
                                  onDelete: () =>
                                      _confirmDelete(context, second),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  );
                  if (i + 2 < ads.length) {
                    rows.add(const SizedBox(height: 12));
                  }
                }
                return Column(children: rows);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openEditDialog(BuildContext context, AdItem ad) async {
    final editTitleCtrl = TextEditingController(text: ad.title);
    final editSubtitleCtrl = TextEditingController(text: ad.subtitle);
    final editSponsorCtrl = TextEditingController(text: ad.sponsorName);
    final editInstagramCtrl = TextEditingController(text: ad.instagramUrl);
    final editFacebookCtrl = TextEditingController(text: ad.facebookUrl);
    final editUrlCtrl = TextEditingController(
      text: (ad.mediaUrl.startsWith('http://') ||
              ad.mediaUrl.startsWith('https://'))
          ? ad.mediaUrl
          : '',
    );
    var editMediaUrl = ad.mediaUrl;
    var editMediaType = ad.mediaType;
    var editDuration = ad.effectiveDurationSeconds;
    var editIsActive = ad.isActive;
    var isPickingEdit = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: AppTheme.surfaceWhite,
              insetPadding: AppResponsive.dialogInsetPadding(ctx),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Customize Advertisement',
                style: GoogleFonts.dmSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              content: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppResponsive.dialogContentWidth(
                    ctx,
                    maxWidth: 460,
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          height: 120,
                          width: double.infinity,
                          child: _buildMediaPreview(
                            editMediaUrl,
                            editMediaType,
                            AppTheme.cardSpecAt(0),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: editTitleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Caption / Title',
                          hintText: 'Optional title',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: editSponsorCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Sponsor / Business Name',
                          hintText: 'Sponsored',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: editSubtitleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Offer / Subtitle',
                          hintText: 'Optional offer or description',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: editInstagramCtrl,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Instagram URL or @handle',
                          hintText: 'https://instagram.com/...',
                          prefixIcon: Icon(Icons.camera_alt_outlined, size: 18),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: editFacebookCtrl,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Facebook Page / Post URL',
                          hintText: 'https://facebook.com/...',
                          prefixIcon: Icon(Icons.facebook_rounded, size: 18),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: editUrlCtrl,
                        onChanged: (val) {
                          final trimmed = val.trim();
                          setDialogState(() {
                            if (trimmed.isNotEmpty) {
                              editMediaUrl = trimmed;
                            }
                          });
                        },
                        decoration: const InputDecoration(
                          labelText: 'Direct Media URL (optional)',
                          hintText: 'https://...',
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: const [3, 5, 8, 10].contains(editDuration)
                            ? editDuration
                            : 3,
                        decoration: const InputDecoration(
                          labelText: 'Display Duration (seconds)',
                          prefixIcon: Icon(Icons.timer_outlined, size: 18),
                        ),
                        items: const [3, 5, 8, 10]
                            .map(
                              (sec) => DropdownMenuItem<int>(
                                value: sec,
                                child: Text('$sec seconds'),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => editDuration = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: isPickingEdit
                            ? null
                            : () async {
                                if (!await AppPermissionService
                                    .ensureFilesPermission(ctx)) {
                                  return;
                                }
                                if (!ctx.mounted) return;
                                setDialogState(() => isPickingEdit = true);
                                try {
                                  final picked = await FilePicker.pickFiles(
                                    type: editMediaType == AdMediaType.video
                                        ? FileType.video
                                        : FileType.image,
                                  );
                                  if (!ctx.mounted) return;
                                  if (picked.isNotEmpty) {
                                    final file = picked.single;
                                    final ext = (file.extension ??
                                            (editMediaType == AdMediaType.video
                                                ? 'mp4'
                                                : 'png'))
                                        .toLowerCase();
                                    String resolved = '';
                                    if (editMediaType == AdMediaType.image) {
                                      final bytes = await file.readAsBytes();
                                      if (bytes.isNotEmpty) {
                                        final mime =
                                            ext == 'jpg' ? 'jpeg' : ext;
                                        resolved =
                                            'data:image/$mime;base64,${base64Encode(bytes)}';
                                      } else if (file.path != null &&
                                          file.path!.isNotEmpty) {
                                        resolved = file.path!;
                                      }
                                    } else if (kIsWeb) {
                                      final bytes = await file.readAsBytes();
                                      if (bytes.isNotEmpty) {
                                        resolved =
                                            'data:video/$ext;base64,${base64Encode(bytes)}';
                                      }
                                    } else if (file.path != null &&
                                        file.path!.isNotEmpty) {
                                      resolved = file.path!;
                                    }
                                    if (ctx.mounted && resolved.isNotEmpty) {
                                      setDialogState(() {
                                        editMediaUrl = resolved;
                                        editUrlCtrl.clear();
                                      });
                                    }
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setDialogState(() => isPickingEdit = false);
                                  }
                                }
                              },
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(
                          isPickingEdit ? 'Selecting...' : 'Replace Media File',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final newTitle = editTitleCtrl.text.trim();
                    final newSubtitle = editSubtitleCtrl.text.trim();
                    final newSponsor = editSponsorCtrl.text.trim().isNotEmpty
                        ? editSponsorCtrl.text.trim()
                        : 'Sponsored';
                    final newIg = _normalizeSocialUrl(
                      editInstagramCtrl.text,
                      isInstagram: true,
                    );
                    final newFb = _normalizeSocialUrl(
                      editFacebookCtrl.text,
                      isInstagram: false,
                    );
                    final newMedia = editMediaUrl.trim();
                    if (newMedia.isEmpty && newTitle.isEmpty) {
                      showGlassAlert(
                        ctx,
                        'Provide a title or media file.',
                        isError: true,
                      );
                      return;
                    }
                    Navigator.of(ctx).pop();
                    final res = await Repository.instance.updateAd(
                      ad.copyWith(
                        title: newTitle,
                        subtitle: newSubtitle,
                        sponsorName: newSponsor,
                        instagramUrl: newIg,
                        facebookUrl: newFb,
                        mediaType: editMediaType,
                        mediaUrl: newMedia,
                        isActive: editIsActive,
                        durationSeconds: editDuration,
                      ),
                    );
                    if (context.mounted) {
                      if (res['success'] == true) {
                        showGlassAlert(context, 'Advertisement updated & synced');
                      } else {
                        showGlassAlert(
                          context,
                          res['message']?.toString() ?? 'Update sync failed',
                          isError: true,
                        );
                      }
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    editTitleCtrl.dispose();
    editSubtitleCtrl.dispose();
    editSponsorCtrl.dispose();
    editInstagramCtrl.dispose();
    editFacebookCtrl.dispose();
    editUrlCtrl.dispose();
  }

  Future<void> _confirmDelete(BuildContext context, AdItem ad) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Delete Advertisement?',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Remove "${ad.title.isNotEmpty ? ad.title : 'Untitled Ad'}" from member dashboards?',
          style: GoogleFonts.dmSans(fontSize: 13.5, color: AppTheme.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final res = await Repository.instance.removeAd(ad.id);
      if (context.mounted) {
        if (res['success'] == true) {
          showGlassAlert(context, 'Advertisement deleted');
        } else {
          showGlassAlert(
            context,
            res['message']?.toString() ?? 'Could not delete advertisement',
            isError: true,
          );
        }
      }
    }
  }

  static Widget _buildMediaPreview(
    String rawUrl,
    AdMediaType mediaType,
    CardColorSpec spec,
  ) =>
      _buildAdMediaPreview(rawUrl, mediaType, spec);
}

Widget _buildAdMediaPreview(
  String rawUrl,
  AdMediaType mediaType,
  CardColorSpec spec,
) {
  final url = rawUrl.trim();
  if (mediaType == AdMediaType.video || url.isEmpty) {
    return Container(
      color: spec.iconBg.withValues(alpha: 0.9),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            mediaType == AdMediaType.video
                ? Icons.play_circle_outline_rounded
                : Icons.image_outlined,
            color: spec.iconColor,
            size: 32,
          ),
          if (mediaType == AdMediaType.video && url.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Video ready (10s muted)',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: spec.iconColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  if (url.startsWith('data:image/')) {
    final bytes = _AdsUploadSectionState._decodeDataUriCached(url);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        cacheWidth: 480,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _fallbackAdBox(spec),
      );
    }
    return _fallbackAdBox(spec);
  }

  if (url.startsWith('http://') || url.startsWith('https://')) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      cacheWidth: 480,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _fallbackAdBox(spec),
    );
  }

  if (url.startsWith('assets/')) {
    return Image.asset(
      url,
      fit: BoxFit.cover,
      cacheWidth: 480,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _fallbackAdBox(spec),
    );
  }

  if (!kIsWeb) {
    return Image.file(
      File(url),
      fit: BoxFit.cover,
      cacheWidth: 480,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _fallbackAdBox(spec),
    );
  }

  return _fallbackAdBox(spec);
}

Widget _fallbackAdBox(CardColorSpec spec) {
  return Container(
    color: spec.iconBg.withValues(alpha: 0.9),
    alignment: Alignment.center,
    child: Icon(Icons.broken_image_outlined, color: spec.iconColor, size: 28),
  );
}

class _FormatOptionCard extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _FormatOptionCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.blueTint
              : Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? AppTheme.primaryBlue : AppTheme.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? AppTheme.primaryBlue : AppTheme.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppTheme.primaryBlue : AppTheme.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.dmSans(
                      fontSize: 10.5,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublishedAdCard extends StatelessWidget {
  final AdItem ad;
  final CardColorSpec colorSpec;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PublishedAdCard({
    required this.ad,
    required this.colorSpec,
    required this.onEdit,
    required this.onDelete,
  });

  Widget _miniBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.dmSans(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = ad.mediaType == AdMediaType.video;

    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 12,
      colorSpec: colorSpec,
      enableBlur: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: SizedBox(
              height: 112,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildAdMediaPreview(
                    ad.mediaUrl,
                    ad.mediaType,
                    colorSpec,
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.60),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isVideo ? 'VIDEO • 10s' : 'IMAGE • 3s',
                        style: GoogleFonts.dmSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ad.title.isNotEmpty ? ad.title : 'Untitled Ad',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit Ad',
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      color: AppTheme.primaryBlue,
                      onPressed: onEdit,
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      tooltip: 'Delete Ad',
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      color: AppTheme.danger,
                      onPressed: onDelete,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                if (ad.sponsorName.isNotEmpty ||
                    ad.instagramUrl.isNotEmpty ||
                    ad.facebookUrl.isNotEmpty ||
                    !ad.isActive)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (ad.sponsorName.isNotEmpty &&
                            ad.sponsorName != 'Sponsored')
                          _miniBadge(ad.sponsorName, AppTheme.primaryBlue),
                        if (ad.instagramUrl.isNotEmpty)
                          _miniBadge('Instagram', const Color(0xFFE1306C)),
                        if (ad.facebookUrl.isNotEmpty)
                          _miniBadge('Facebook', const Color(0xFF1877F2)),
                        if (!ad.isActive)
                          _miniBadge('Paused', AppTheme.muted),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
