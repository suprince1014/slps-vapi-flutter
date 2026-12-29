import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TrusteePhotoAvatar extends StatelessWidget {
  final String photo;
  final String name;
  final double width;
  final double height;
  final double borderRadius;
  final Color? fallbackBgColor;
  final Color? fallbackTextColor;
  final bool circleFallback;
  final bool fullResolution;

  const TrusteePhotoAvatar({
    super.key,
    required this.photo,
    required this.name,
    this.width = 58,
    this.height = 72,
    this.borderRadius = 8,
    this.fallbackBgColor,
    this.fallbackTextColor,
    this.circleFallback = true,
    this.fullResolution = false,
  });

  String _initials() {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'T';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};

  Uint8List? _tryDecodeDataUri(String value) {
    final cached = _decodedCache[value];
    if (cached != null) return cached;
    final idx = value.indexOf('base64,');
    if (idx == -1) return null;
    try {
      final raw = value.substring(idx + 7).replaceAll(RegExp(r'\s+'), '');
      if (raw.isEmpty) return null;
      final decoded = base64Decode(raw);
      if (_decodedCache.length >= 120) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[value] = decoded;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  Widget _buildFallback() {
    if (circleFallback) {
      final radius = (width < height ? width : height) / 2.2;
      return CircleAvatar(
        radius: radius.clamp(18.0, 40.0),
        backgroundColor: fallbackBgColor,
        child: Text(
          _initials(),
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.bold,
            fontSize: (radius * 0.62).clamp(13.0, 22.0),
            color: fallbackTextColor,
          ),
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fallbackBgColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials(),
        style: GoogleFonts.dmSans(
          fontWeight: FontWeight.bold,
          fontSize: 18,
          color: fallbackTextColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final src = photo.trim();
    if (src.isEmpty) {
      return _buildFallback();
    }

    Widget? imageWidget;
    final lower = src.toLowerCase();
    final int? decodeWidth = fullResolution
        ? null
        : (width.isFinite && width > 0
            ? (width * 3).round().clamp(140, 800)
            : 800);

    if (lower.startsWith('data:image/')) {
      final bytes = _tryDecodeDataUri(src);
      if (bytes != null) {
        imageWidget = Image.memory(
          bytes,
          width: width,
          height: height,
          cacheWidth: decodeWidth,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _buildFallback(),
        );
      }
    } else if (lower.startsWith('http://') || lower.startsWith('https://')) {
      imageWidget = Image.network(
        src,
        width: width,
        height: height,
        cacheWidth: decodeWidth,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    } else {
      imageWidget = Image.asset(
        src,
        width: width,
        height: height,
        cacheWidth: decodeWidth,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }

    if (imageWidget == null) {
      return _buildFallback();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: imageWidget,
    );
  }
}
