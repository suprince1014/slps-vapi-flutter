import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/media_picker_service.dart';
import '../services/permission_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'glass_toast.dart';
import 'trustee_photo_avatar.dart';

/// Reusable circular profile avatar supporting base64 data URIs, URLs, and initials.
class ProfileAvatar extends StatelessWidget {
  final String photo;
  final String name;
  final double radius;
  final Color? fallbackBgColor;
  final Color? fallbackTextColor;
  final bool showEditBadge;
  final VoidCallback? onTap;

  const ProfileAvatar({
    super.key,
    required this.photo,
    required this.name,
    this.radius = 24,
    this.fallbackBgColor,
    this.fallbackTextColor,
    this.showEditBadge = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final avatar = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: TrusteePhotoAvatar(
          photo: photo,
          name: name,
          width: size,
          height: size,
          borderRadius: radius,
          fallbackBgColor: fallbackBgColor ?? AppTheme.greenLight,
          fallbackTextColor: fallbackTextColor ?? AppTheme.greenDark,
          circleFallback: true,
        ),
      ),
    );

    final Widget content = showEditBadge
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              avatar,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: EdgeInsets.all((radius * 0.16).clamp(3.0, 6.0)),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.8),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    size: (radius * 0.42).clamp(11.0, 15.0),
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          )
        : avatar;

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: content,
      ),
    );
  }
}

/// Opens a cross-platform photo uploader with a circular pan/zoom crop preview.
///
/// Returns:
/// - A compact `data:image/png;base64,...` string when saved
/// - `''` (empty string) when the user explicitly removes the photo
/// - `null` when cancelled
Future<String?> pickAndAdjustProfilePhoto(
  BuildContext context, {
  required String currentPhoto,
  required String name,
  String title = 'Upload Profile Photo',
  bool allowRemove = true,
  bool isSquare = false,
  bool highResolution = false,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _ProfilePhotoPickerDialog(
      currentPhoto: currentPhoto,
      name: name,
      title: title,
      allowRemove: allowRemove,
      isSquare: isSquare,
      highResolution: highResolution,
    ),
  );
}

class _ProfilePhotoPickerDialog extends StatefulWidget {
  final String currentPhoto;
  final String name;
  final String title;
  final bool allowRemove;
  final bool isSquare;
  final bool highResolution;

  const _ProfilePhotoPickerDialog({
    required this.currentPhoto,
    required this.name,
    required this.title,
    required this.allowRemove,
    this.isSquare = false,
    this.highResolution = false,
  });

  @override
  State<_ProfilePhotoPickerDialog> createState() =>
      _ProfilePhotoPickerDialogState();
}

class _ProfilePhotoPickerDialogState extends State<_ProfilePhotoPickerDialog> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();

  Uint8List? _selectedBytes;
  String _initialPhotoUrl = '';
  double _zoom = 1.0;
  int _quarterTurns = 0;
  bool _isPicking = false;
  bool _isSaving = false;
  bool _markedRemoved = false;

  static const double _previewSize = 220.0;

  @override
  void initState() {
    super.initState();
    _initFromCurrent(widget.currentPhoto.trim());
    _transformCtrl.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    super.dispose();
  }

  void _initFromCurrent(String src) {
    if (src.isEmpty) return;
    if (src.toLowerCase().startsWith('data:image/')) {
      final idx = src.indexOf('base64,');
      if (idx != -1) {
        try {
          final raw = src.substring(idx + 7).replaceAll(RegExp(r'\s+'), '');
          _selectedBytes = base64Decode(raw);
          return;
        } catch (_) {}
      }
    }
    _initialPhotoUrl = src;
  }

  void _onTransformChanged() {
    final scale = _transformCtrl.value.getMaxScaleOnAxis().clamp(1.0, 3.0);
    if ((scale - _zoom).abs() > 0.02 && mounted) {
      setState(() => _zoom = scale);
    }
  }

  void _applyZoom(double targetScale) {
    final clamped = targetScale.clamp(1.0, 3.0);
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    final safeCurrent = currentScale <= 0.001 ? 1.0 : currentScale;
    final ratio = clamped / safeCurrent;
    const center = Offset(_previewSize / 2, _previewSize / 2);
    final next = Matrix4.copy(_transformCtrl.value)
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..scaleByDouble(ratio, ratio, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);

    // Keep the image covering the circular viewport when zooming back out.
    final minOffset = -_previewSize * (clamped - 1.0);
    final storage = next.storage;
    storage[12] = storage[12].clamp(minOffset, 0.0);
    storage[13] = storage[13].clamp(minOffset, 0.0);

    _transformCtrl.value = next;
    setState(() => _zoom = clamped);
  }

  void _resetTransform() {
    _transformCtrl.value = Matrix4.identity();
    setState(() {
      _zoom = 1.0;
      _quarterTurns = 0;
    });
  }

  Future<void> _pickPhoto() async {
    if (_isPicking || _isSaving) return;
    if (!await AppPermissionService.ensureFilesPermission(context)) return;
    if (!mounted) return;
    setState(() => _isPicking = true);
    try {
      final result = await FilePicker.pickFiles(type: FileType.image);
      if (!mounted) return;

      if (result.isNotEmpty) {
        final file = result.single;
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        if (bytes.isNotEmpty) {
          setState(() {
            _selectedBytes = bytes;
            _initialPhotoUrl = '';
            _markedRemoved = false;
            _isPicking = false;
          });
          _resetTransform();
          return;
        }
      }
    } catch (_) {
      if (!kIsWeb && mounted) {
        final fallbackUri = await MediaPickerService.pickImageAsDataUri();
        if (!mounted) return;
        if (fallbackUri != null && fallbackUri.isNotEmpty) {
          final idx = fallbackUri.indexOf('base64,');
          if (idx != -1) {
            final bytes = base64Decode(
              fallbackUri.substring(idx + 7).replaceAll(RegExp(r'\s+'), ''),
            );
            setState(() {
              _selectedBytes = bytes;
              _initialPhotoUrl = '';
              _markedRemoved = false;
              _isPicking = false;
            });
            _resetTransform();
            return;
          }
        }
      }
      if (mounted) {
        showGlassAlert(
          context,
          'Could not open photo picker. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _saveCroppedPhoto() async {
    if (_isSaving) return;
    if (_markedRemoved ||
        (_selectedBytes == null && _initialPhotoUrl.isEmpty)) {
      Navigator.of(context).pop('');
      return;
    }

    setState(() => _isSaving = true);
    try {
      // Allow any frame pending from slider/drag to paint cleanly
      await Future.delayed(const Duration(milliseconds: 30));
      final boundary = _cropKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) setState(() => _isSaving = false);
        return;
      }

      // Render crisp HD crop for highResolution (e.g. Matrimonial biodata) or
      // compact crop for avatar fields.
      final ratios = widget.highResolution
          ? const [3.0, 2.5, 2.0]
          : (widget.isSquare
              ? const [2.0, 1.6, 1.3, 1.0, 0.75]
              : const [1.5, 1.0, 0.75, 0.55]);
      final maxBase64Len = widget.highResolution ? 900000 : 46000;
      String? dataUri;
      for (final ratio in ratios) {
        final image = await boundary.toImage(pixelRatio: ratio);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (byteData == null) continue;
        final candidate =
            'data:image/png;base64,${base64Encode(byteData.buffer.asUint8List())}';
        dataUri = candidate;
        if (candidate.length <= maxBase64Len) break;
      }

      if (dataUri == null) {
        throw Exception('Failed to encode photo');
      }
      if (!mounted) return;
      Navigator.of(context).pop(dataUri);
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        showGlassAlert(
          context,
          'Unable to process selected photo. Please try another image.',
          isError: true,
        );
      }
    }
  }

  bool get _hasActivePhoto =>
      !_markedRemoved && (_selectedBytes != null || _initialPhotoUrl.isNotEmpty);

  Widget _buildPreviewContent() {
    if (_markedRemoved) {
      return Container(
        color: AppTheme.greenLight,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_outline_rounded,
                size: 56, color: AppTheme.greenDark),
            const SizedBox(height: 6),
            Text(
              'No photo selected',
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.greenDark,
              ),
            ),
          ],
        ),
      );
    }

    if (_selectedBytes != null) {
      return RotatedBox(
        quarterTurns: _quarterTurns,
        child: Image.memory(
          _selectedBytes!,
          width: _previewSize,
          height: _previewSize,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    if (_initialPhotoUrl.isNotEmpty) {
      return RotatedBox(
        quarterTurns: _quarterTurns,
        child: Image.network(
          _initialPhotoUrl,
          width: _previewSize,
          height: _previewSize,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => Container(
            color: AppTheme.greenLight,
            alignment: Alignment.center,
            child: Icon(Icons.broken_image_outlined,
                size: 40, color: AppTheme.greenDark),
          ),
        ),
      );
    }

    return Container(
      color: AppTheme.greenLight,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_a_photo_outlined,
              size: 48, color: AppTheme.greenDark),
          const SizedBox(height: 8),
          Text(
            'Tap "Choose Photo"',
            style: GoogleFonts.dmSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.greenDark,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.paper,
      insetPadding: AppResponsive.dialogInsetPadding(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.account_circle_outlined,
              color: AppTheme.primaryBlue, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    color: AppTheme.ink,
                  ),
                ),
                if (widget.name.trim().isNotEmpty)
                  Text(
                    widget.name.trim(),
                    style: GoogleFonts.dmSans(
                      fontSize: 11.5,
                      color: AppTheme.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: AppResponsive.dialogContentWidth(context, maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Crop area (circle for profile, square for trustee)
              Container(
                width: _previewSize + 12,
                height: _previewSize + 12,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: widget.isSquare ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius:
                      widget.isSquare ? BorderRadius.circular(16) : null,
                  border: Border.all(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.45),
                    width: 2.5,
                  ),
                  color: AppTheme.surfaceWhite,
                ),
                child: RepaintBoundary(
                  key: _cropKey,
                  child: widget.isSquare
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: _previewSize,
                            height: _previewSize,
                            child: _hasActivePhoto
                                ? InteractiveViewer(
                                    transformationController: _transformCtrl,
                                    minScale: 1.0,
                                    maxScale: 3.0,
                                    panEnabled: true,
                                    scaleEnabled: true,
                                    child: _buildPreviewContent(),
                                  )
                                : _buildPreviewContent(),
                          ),
                        )
                      : ClipOval(
                          child: SizedBox(
                            width: _previewSize,
                            height: _previewSize,
                            child: _hasActivePhoto
                                ? InteractiveViewer(
                                    transformationController: _transformCtrl,
                                    minScale: 1.0,
                                    maxScale: 3.0,
                                    panEnabled: true,
                                    scaleEnabled: true,
                                    child: _buildPreviewContent(),
                                  )
                                : _buildPreviewContent(),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              if (_hasActivePhoto) ...[
                Text(
                  'Drag to reposition • Pinch or slide to adjust size',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    color: AppTheme.muted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.zoom_out, size: 18, color: AppTheme.muted),
                    Expanded(
                      child: Slider(
                        value: _zoom.clamp(1.0, 3.0),
                        min: 1.0,
                        max: 3.0,
                        divisions: 40,
                        activeColor: AppTheme.primaryBlue,
                        onChanged: _applyZoom,
                      ),
                    ),
                    Icon(Icons.zoom_in, size: 18, color: AppTheme.muted),
                    IconButton(
                      tooltip: 'Rotate 90°',
                      icon: const Icon(Icons.rotate_right_rounded, size: 18),
                      onPressed: () =>
                          setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                    ),
                    IconButton(
                      tooltip: 'Reset Position & Zoom',
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      onPressed: _resetTransform,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isPicking || _isSaving ? null : _pickPhoto,
                    icon: _isPicking
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.photo_library_outlined, size: 16),
                    label: Text(
                      _hasActivePhoto ? 'Change Photo' : 'Choose Photo',
                      style: GoogleFonts.dmSans(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (widget.allowRemove && _hasActivePhoto)
                    TextButton.icon(
                      onPressed: _isSaving
                          ? null
                          : () {
                              setState(() {
                                _selectedBytes = null;
                                _initialPhotoUrl = '';
                                _markedRemoved = true;
                              });
                              _resetTransform();
                            },
                      icon: const Icon(Icons.delete_outline,
                          size: 16, color: Colors.redAccent),
                      label: Text(
                        'Remove',
                        style: GoogleFonts.dmSans(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(null),
          child: Text('Cancel', style: GoogleFonts.dmSans(color: AppTheme.muted)),
        ),
        ElevatedButton.icon(
          onPressed: _isSaving || _isPicking ? null : _saveCroppedPhoto,
          icon: _isSaving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 16),
          label: Text(_markedRemoved ? 'Remove Photo' : 'Save Photo'),
        ),
      ],
    );
  }
}

/// Opens an HD Rectangular Image Crop, Rotate & Zoom dialog for Notices and Ads.
/// Returns a high-resolution `data:image/png;base64,...` URI, or `null` if cancelled.
Future<String?> pickAndEditBannerImage(
  BuildContext context, {
  String currentImage = '',
  String title = 'Crop & Edit Image',
  double initialAspectRatio = 16 / 9,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BannerImageCropDialog(
      currentImage: currentImage,
      title: title,
      initialAspectRatio: initialAspectRatio,
    ),
  );
}

class _BannerImageCropDialog extends StatefulWidget {
  final String currentImage;
  final String title;
  final double initialAspectRatio;

  const _BannerImageCropDialog({
    required this.currentImage,
    required this.title,
    required this.initialAspectRatio,
  });

  @override
  State<_BannerImageCropDialog> createState() => _BannerImageCropDialogState();
}

class _BannerImageCropDialogState extends State<_BannerImageCropDialog> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();

  Uint8List? _selectedBytes;
  String _initialUrl = '';
  double _zoom = 1.0;
  int _quarterTurns = 0;
  late double _aspectRatio;
  bool _isPicking = false;
  bool _isSaving = false;

  static const List<Map<String, dynamic>> _aspectPresets = [
    {'label': '16:9', 'ratio': 16 / 9},
    {'label': '4:3', 'ratio': 4 / 3},
    {'label': '3:2', 'ratio': 3 / 2},
    {'label': '1:1', 'ratio': 1.0},
  ];

  @override
  void initState() {
    super.initState();
    _aspectRatio = widget.initialAspectRatio;
    final src = widget.currentImage.trim();
    if (src.toLowerCase().startsWith('data:image/')) {
      final idx = src.indexOf('base64,');
      if (idx != -1) {
        try {
          _selectedBytes = base64Decode(
            src.substring(idx + 7).replaceAll(RegExp(r'\s+'), ''),
          );
        } catch (_) {}
      }
    } else if (src.isNotEmpty) {
      _initialUrl = src;
    }
    _transformCtrl.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _transformCtrl.value.getMaxScaleOnAxis().clamp(1.0, 4.0);
    if ((scale - _zoom).abs() > 0.02 && mounted) {
      setState(() => _zoom = scale);
    }
  }

  void _applyZoom(double targetScale) {
    final clamped = targetScale.clamp(1.0, 4.0);
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    final safeCurrent = currentScale <= 0.001 ? 1.0 : currentScale;
    final ratio = clamped / safeCurrent;
    const center = Offset(150, 95);
    final next = Matrix4.copy(_transformCtrl.value)
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..scaleByDouble(ratio, ratio, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
    _transformCtrl.value = next;
    setState(() => _zoom = clamped);
  }

  void _resetTransform() {
    _transformCtrl.value = Matrix4.identity();
    setState(() {
      _zoom = 1.0;
      _quarterTurns = 0;
    });
  }

  Future<void> _pickImage() async {
    if (_isPicking || _isSaving) return;
    if (!await AppPermissionService.ensureFilesPermission(context)) return;
    if (!mounted) return;
    setState(() => _isPicking = true);
    try {
      final result = await FilePicker.pickFiles(type: FileType.image);
      if (!mounted) return;
      if (result.isNotEmpty) {
        final bytes = await result.single.readAsBytes();
        if (!mounted) return;
        if (bytes.isNotEmpty) {
          setState(() {
            _selectedBytes = bytes;
            _initialUrl = '';
          });
          _resetTransform();
          return;
        }
      }
    } catch (_) {
      if (!kIsWeb && mounted) {
        final fallbackUri = await MediaPickerService.pickImageAsDataUri();
        if (!mounted) return;
        if (fallbackUri != null && fallbackUri.isNotEmpty) {
          final idx = fallbackUri.indexOf('base64,');
          if (idx != -1) {
            final bytes = base64Decode(
              fallbackUri.substring(idx + 7).replaceAll(RegExp(r'\s+'), ''),
            );
            setState(() {
              _selectedBytes = bytes;
              _initialUrl = '';
            });
            _resetTransform();
            return;
          }
        }
      }
      if (mounted) {
        showGlassAlert(context, 'Could not pick image.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _saveHdImage() async {
    if (_isSaving) return;
    if (_selectedBytes == null && _initialUrl.isEmpty) {
      Navigator.of(context).pop(null);
      return;
    }
    setState(() => _isSaving = true);
    try {
      await Future.delayed(const Duration(milliseconds: 30));
      final boundary = _cropKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) setState(() => _isSaving = false);
        return;
      }
      // Render crisp HD image (3.0x pixel ratio -> ~1020px wide)
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) throw Exception('Encoding failed');
      final dataUri =
          'data:image/png;base64,${base64Encode(byteData.buffer.asUint8List())}';
      if (!mounted) return;
      Navigator.of(context).pop(dataUri);
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        showGlassAlert(context, 'Failed to process image.', isError: true);
      }
    }
  }

  bool get _hasImage => _selectedBytes != null || _initialUrl.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final maxW = AppResponsive.dialogContentWidth(context, maxWidth: 440);
    final previewW = maxW.clamp(240.0, 360.0);

    return AlertDialog(
      backgroundColor: AppTheme.paper,
      insetPadding: AppResponsive.dialogInsetPadding(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.crop_rounded, color: AppTheme.primaryBlue, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.w700,
                fontSize: 15.5,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: maxW,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Aspect Ratio Presets
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: _aspectPresets.map((p) {
                  final r = p['ratio'] as double;
                  final isSel = (_aspectRatio - r).abs() < 0.01;
                  return ChoiceChip(
                    label: Text(p['label'] as String),
                    selected: isSel,
                    selectedColor: AppTheme.greenLight,
                    onSelected: (_) => setState(() => _aspectRatio = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              // Rectangular HD Crop Box
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.45),
                    width: 2,
                  ),
                  color: AppTheme.surfaceWhite,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: RepaintBoundary(
                    key: _cropKey,
                    child: SizedBox(
                      width: previewW,
                      height: (previewW / _aspectRatio).clamp(140.0, 320.0),
                      child: _hasImage
                          ? InteractiveViewer(
                              transformationController: _transformCtrl,
                              minScale: 1.0,
                              maxScale: 4.0,
                              panEnabled: true,
                              scaleEnabled: true,
                              child: RotatedBox(
                                quarterTurns: _quarterTurns,
                                child: _selectedBytes != null
                                    ? Image.memory(
                                        _selectedBytes!,
                                        fit: BoxFit.contain,
                                        gaplessPlayback: true,
                                      )
                                    : Image.network(
                                        _initialUrl,
                                        fit: BoxFit.contain,
                                        gaplessPlayback: true,
                                      ),
                              ),
                            )
                          : Container(
                              color: AppTheme.greenLight,
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.add_photo_alternate_outlined,
                                      size: 44, color: AppTheme.greenDark),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tap "Choose Image" below',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.greenDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              if (_hasImage) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.zoom_out, size: 18, color: AppTheme.muted),
                    Expanded(
                      child: Slider(
                        value: _zoom.clamp(1.0, 4.0),
                        min: 1.0,
                        max: 4.0,
                        divisions: 45,
                        activeColor: AppTheme.primaryBlue,
                        onChanged: _applyZoom,
                      ),
                    ),
                    Icon(Icons.zoom_in, size: 18, color: AppTheme.muted),
                    IconButton(
                      tooltip: 'Rotate 90°',
                      icon: const Icon(Icons.rotate_right_rounded, size: 18),
                      onPressed: () =>
                          setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                    ),
                    IconButton(
                      tooltip: 'Reset',
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      onPressed: _resetTransform,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _isPicking || _isSaving ? null : _pickImage,
                icon: _isPicking
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library_outlined, size: 16),
                label: Text(_hasImage ? 'Change Image' : 'Choose Image'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: (_isSaving || _isPicking || !_hasImage)
              ? null
              : _saveHdImage,
          icon: _isSaving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.check_rounded, size: 16),
          label: const Text('Use HD Image'),
        ),
      ],
    );
  }
}
