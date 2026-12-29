import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/dashboard_models.dart';
import '../services/permission_service.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'glass_toast.dart';
import 'blurred_dialog.dart';
import 'branded_share_card.dart';
import 'profile_photo_picker_dialog.dart';

/// Opens a responsive Notice Detail Box when any member or admin taps a notice.
/// Tap outside (blank space) or press Back/Close to dismiss.
Future<void> showNoticeDetailDialog(
  BuildContext context,
  AnnouncementItem notice,
) {
  final isUrgent = notice.priority.toLowerCase() == 'urgent';
  final isImportant = notice.priority.toLowerCase() == 'important';

  return showBlurredDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: AppTheme.surfaceWhite,
      insetPadding: AppResponsive.dialogInsetPadding(ctx),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 540),
          maxHeight: AppResponsive.bottomSheetHeight(ctx, fraction: 0.88),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              decoration: BoxDecoration(
                color: AppTheme.paper,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(bottom: BorderSide(color: AppTheme.line)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded,
                        size: 20, color: AppTheme.ink),
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isUrgent
                          ? AppTheme.dangerLight
                          : (isImportant
                              ? AppTheme.terracottaLight
                              : AppTheme.greenLight),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      notice.priority.toUpperCase(),
                      style: GoogleFonts.dmSans(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: isUrgent
                            ? AppTheme.danger
                            : (isImportant
                                ? AppTheme.terracotta
                                : AppTheme.greenDark),
                      ),
                    ),
                  ),
                  if (notice.pinned) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.goldLight,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        'PINNED',
                        style: GoogleFonts.dmSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.gold,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    notice.publishedDate,
                    style:
                        GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted),
                  ),
                  IconButton(
                    icon: Icon(Icons.share_rounded,
                        size: 19, color: AppTheme.primaryBlue),
                    tooltip: 'Share Poster',
                    onPressed: () => showBrandedShareCardDialog(
                      ctx,
                      type: BrandedCardType.noticePoster,
                      title: notice.title,
                      subtitle: notice.description,
                      badge: '${notice.priority.toUpperCase()} NOTICE',
                      footerNote: 'Published ${notice.publishedDate}',
                      deepLinkUrl: buildSlpsDeepLink(
                        type: 'notice',
                        id: notice.id,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close,
                        size: 20, color: AppTheme.muted),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.title,
                      style: GoogleFonts.dmSans(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Issued by: ${notice.publishedBy}',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.greenDark,
                      ),
                    ),
                    Divider(color: AppTheme.line, height: 20),
                    if (notice.imageList.isNotEmpty) ...[
                      for (final img in notice.imageList) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: buildNoticeHdImage(img),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    SelectableText(
                      notice.description,
                      style: GoogleFonts.dmSans(
                        fontSize: 13.5,
                        color: AppTheme.ink,
                        height: 1.55,
                      ),
                    ),
                    if (notice.attachment.trim().isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.paper,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.line),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.terracottaLight,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.picture_as_pdf_rounded,
                                color: AppTheme.terracotta,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    notice.attachmentName.trim().isNotEmpty
                                        ? notice.attachmentName.trim()
                                        : 'Notice_Circular.pdf',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  Text(
                                    'PDF Circular Attachment',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 11,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.terracotta,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.download_rounded, size: 15),
                              label: Text(
                                'Open PDF',
                                style: GoogleFonts.dmSans(
                                    fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                              onPressed: () => _openNoticePdf(ctx, notice),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (notice.linkUrl.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.blueLight,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppTheme.blue.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.link_rounded,
                                color: AppTheme.blue, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                notice.linkUrl.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.open_in_new_rounded,
                                  size: 14),
                              label: Text(
                                'Open Link',
                                style: GoogleFonts.dmSans(
                                    fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                              onPressed: () =>
                                  _openExternalUrl(ctx, notice.linkUrl.trim()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.line)),
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Close',
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w700, color: AppTheme.ink),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

final Map<String, Uint8List> _noticeImageDecodeCache = <String, Uint8List>{};

Widget buildNoticeHdImage(String src) {
  final lower = src.toLowerCase();
  if (lower.startsWith('data:image/')) {
    var bytes = _noticeImageDecodeCache[src];
    if (bytes == null) {
      final idx = src.indexOf('base64,');
      if (idx != -1) {
        try {
          bytes = base64Decode(
            src.substring(idx + 7).replaceAll(RegExp(r'\s+'), ''),
          );
          if (_noticeImageDecodeCache.length >= 40) {
            _noticeImageDecodeCache.remove(_noticeImageDecodeCache.keys.first);
          }
          _noticeImageDecodeCache[src] = bytes;
        } catch (_) {}
      }
    }
    if (bytes != null) {
      return Image.memory(
        bytes,
        width: double.infinity,
        cacheWidth: 960,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
  }
  return Image.network(
    src,
    width: double.infinity,
    cacheWidth: 960,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    loadingBuilder: (context, child, progress) {
      if (progress == null) return child;
      return Container(
        height: 140,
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
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

Future<void> _openExternalUrl(BuildContext context, String rawUrl) async {
  var url = rawUrl.trim();
  if (!url.startsWith('http://') && !url.startsWith('https://')) {
    url = 'https://$url';
  }
  final uri = Uri.tryParse(url);
  if (uri == null) {
    showGlassAlert(context, 'Invalid URL: $rawUrl', isError: true);
    return;
  }
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showGlassAlert(context, 'Could not open link.', isError: true);
    }
  } catch (_) {
    if (context.mounted) {
      showGlassAlert(context, 'Could not open link.', isError: true);
    }
  }
}

Future<void> _openNoticePdf(
    BuildContext context, AnnouncementItem notice) async {
  final att = notice.attachment.trim();
  if (att.isEmpty) return;

  final lower = att.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    await _openExternalUrl(context, att);
    return;
  }

  if (lower.startsWith('data:application/pdf;base64,')) {
    final base64Str =
        att.substring('data:application/pdf;base64,'.length).trim();
    if (kIsWeb) {
      final uri = Uri.tryParse(att);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    try {
      final bytes = base64Decode(base64Str);
      final safeName = (notice.attachmentName.trim().isNotEmpty
              ? notice.attachmentName.trim()
              : 'Notice_${notice.id}.pdf')
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final fileName =
          safeName.toLowerCase().endsWith('.pdf') ? safeName : '$safeName.pdf';
      final file = File('${Directory.systemTemp.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      final opened = await launchUrl(
        Uri.file(file.path),
        mode: LaunchMode.externalApplication,
      );
      if (context.mounted) {
        showGlassAlert(
          context,
          opened ? 'Opened PDF: $fileName' : 'Saved PDF to: ${file.path}',
        );
      }
    } catch (_) {
      if (context.mounted) {
        showGlassAlert(context, 'Unable to open PDF attachment.', isError: true);
      }
    }
    return;
  }

  showGlassAlert(
    context,
    'Attachment: ${notice.attachmentName.isNotEmpty ? notice.attachmentName : att}',
  );
}

/// Shared Admin / Chief Admin Notice Editor supporting optional Image, PDF, and URL.
Future<void> showAdminNoticeEditorSheet(
  BuildContext context, {
  AnnouncementItem? editingNotice,
  VoidCallback? onSaved,
}) {
  final isEditing = editingNotice != null;
  final titleCtrl = TextEditingController(text: editingNotice?.title ?? '');
  final descCtrl =
      TextEditingController(text: editingNotice?.description ?? '');
  final imageUrlCtrl = TextEditingController();
  final linkUrlCtrl = TextEditingController(text: editingNotice?.linkUrl ?? '');
  final pdfUrlCtrl = TextEditingController(
    text: (editingNotice?.attachment ?? '').startsWith('http')
        ? editingNotice!.attachment
        : '',
  );

  String priorityVal =
      ['Normal', 'Important', 'Urgent'].contains(editingNotice?.priority)
          ? editingNotice!.priority
          : 'Normal';
  bool pinnedVal = editingNotice?.pinned ?? false;
  bool sendPushVal = !isEditing;
  String targetRoleVal = 'all';
  bool isDraftVal = (editingNotice?.publishedDate.toLowerCase() == 'draft');
  bool postToFbVal = false;
  bool postToIgVal = false;
  final List<String> imageList = List<String>.from(
    editingNotice?.imageList ?? const [],
  );
  String pdfData = editingNotice?.attachment ?? '';
  String pdfName = editingNotice?.attachmentName ?? '';
  bool isSubmitting = false;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1.0,
            child: SafeArea(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight:
                        AppResponsive.bottomSheetHeight(context, fraction: 0.92),
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(20)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 20,
                        offset: Offset(0, -4),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.only(
                    top: 16,
                    left: AppResponsive.pagePadding(context),
                    right: AppResponsive.pagePadding(context),
                    bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppTheme.line,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.terracottaLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'OFFICIAL BROADCAST',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: AppTheme.terracotta,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isEditing
                                        ? 'Edit Announcement'
                                        : 'Publish Announcement',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close,
                                  color: AppTheme.muted, size: 20),
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),
                        Divider(color: AppTheme.line, height: 20),
                        TextField(
                          controller: titleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Notice Title *',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: descCtrl,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Notice Details / Instructions *',
                            alignLabelWithHint: true,
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Optional Media & Attachments Section
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.paper,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'OPTIONAL ATTACHMENTS & LINK',
                                style: GoogleFonts.dmSans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: AppTheme.greenDark,
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Multi-Image Picker / Cropper + URL
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        size: 15),
                                    label: Text(imageList.isEmpty
                                        ? 'Add Image (Crop HD)'
                                        : 'Add Another Image'),
                                    onPressed: () async {
                                      final edited =
                                          await pickAndEditBannerImage(
                                        context,
                                        title: 'Crop & Edit Notice Image',
                                        initialAspectRatio: 16 / 9,
                                      );
                                      if (edited != null && edited.isNotEmpty) {
                                        setModalState(
                                            () => imageList.add(edited));
                                      }
                                    },
                                  ),
                                  if (imageList.isNotEmpty)
                                    Text(
                                      '${imageList.length} image(s) attached',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.greenDark,
                                      ),
                                    ),
                                ],
                              ),
                              if (imageList.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 112,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: imageList.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (_, idx) {
                                      final img = imageList[idx];
                                      return Stack(
                                        children: [
                                          GestureDetector(
                                            onTap: () async {
                                              final edited =
                                                  await pickAndEditBannerImage(
                                                context,
                                                currentImage: img,
                                                title: 'Edit Notice Image',
                                              );
                                              if (edited != null &&
                                                  edited.isNotEmpty) {
                                                setModalState(() =>
                                                    imageList[idx] = edited);
                                              }
                                            },
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: SizedBox(
                                                width: 160,
                                                height: 112,
                                                child: buildNoticeHdImage(img),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 4,
                                            right: 4,
                                            child: InkWell(
                                              onTap: () => setModalState(
                                                  () => imageList.removeAt(idx)),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(4),
                                                decoration: const BoxDecoration(
                                                  color: Colors.black54,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(Icons.close,
                                                    size: 14,
                                                    color: Colors.white),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: imageUrlCtrl,
                                      style: GoogleFonts.dmSans(fontSize: 12.5),
                                      decoration: const InputDecoration(
                                        labelText: 'Or Paste Image URL',
                                        isDense: true,
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  OutlinedButton(
                                    onPressed: () {
                                      final u = imageUrlCtrl.text.trim();
                                      if (u.isEmpty) return;
                                      setModalState(() {
                                        imageList.add(u);
                                        imageUrlCtrl.clear();
                                      });
                                    },
                                    child: const Text('Add'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // PDF Picker / URL
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    icon: Icon(
                                        Icons.picture_as_pdf_outlined,
                                        size: 15,
                                        color: AppTheme.terracotta),
                                    label: Text(pdfData.isEmpty
                                        ? 'Attach PDF'
                                        : 'Change PDF'),
                                    onPressed: () async {
                                      if (!await AppPermissionService
                                          .ensureFilesPermission(ctx)) {
                                        return;
                                      }
                                      final res = await FilePicker.pickFiles(
                                        type: FileType.custom,
                                        allowedExtensions: const ['pdf'],
                                      );
                                      if (res.isEmpty) {
                                        return;
                                      }
                                      final file = res.single;
                                      final bytes = await file.readAsBytes();
                                      if (bytes.isEmpty) {
                                        return;
                                      }
                                      if (bytes.length > 4 * 1024 * 1024) {
                                        if (context.mounted) {
                                          showGlassAlert(
                                            context,
                                            'PDF is larger than 4 MB. Please use a smaller PDF or paste a link.',
                                            isError: true,
                                          );
                                        }
                                        return;
                                      }
                                      setModalState(() {
                                        pdfData =
                                            'data:application/pdf;base64,${base64Encode(bytes)}';
                                        pdfName = file.name;
                                        pdfUrlCtrl.clear();
                                      });
                                    },
                                  ),
                                  if (pdfData.isNotEmpty) ...[
                                    Chip(
                                      avatar: Icon(
                                        Icons.picture_as_pdf,
                                        size: 14,
                                        color: AppTheme.terracotta,
                                      ),
                                      label: Text(
                                        pdfName.isNotEmpty
                                            ? pdfName
                                            : 'Attached PDF',
                                        style:
                                            GoogleFonts.dmSans(fontSize: 11),
                                      ),
                                      onDeleted: () => setModalState(() {
                                        pdfData = '';
                                        pdfName = '';
                                        pdfUrlCtrl.clear();
                                      }),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: pdfUrlCtrl,
                                onChanged: (v) {
                                  if (v.trim().isNotEmpty) {
                                    setModalState(() {
                                      pdfData = v.trim();
                                      if (pdfName.isEmpty) {
                                        pdfName = 'Circular.pdf';
                                      }
                                    });
                                  }
                                },
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                                decoration: const InputDecoration(
                                  labelText: 'Or PDF URL (optional)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),

                              // External Link URL (YouTube, Google Form, Website)
                              TextField(
                                controller: linkUrlCtrl,
                                keyboardType: TextInputType.url,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                                decoration: const InputDecoration(
                                  labelText:
                                      'Link / YouTube / Form URL (optional)',
                                  hintText: 'https://...',
                                  prefixIcon: Icon(Icons.link_rounded, size: 18),
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        ResponsiveFormPair(
                          spacing: 14,
                          first: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PRIORITY LEVEL',
                                style: GoogleFonts.dmSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceAlt,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.line),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: priorityVal,
                                    isExpanded: true,
                                    items: ['Normal', 'Important', 'Urgent']
                                        .map((p) => DropdownMenuItem(
                                              value: p,
                                              child: Text(p,
                                                  style: GoogleFonts.dmSans(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600)),
                                            ))
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setModalState(() => priorityVal = val);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                          second: Material(
                            color: Colors.transparent,
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('Pin to Top',
                                  style: GoogleFonts.dmSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.ink)),
                              subtitle: Text('Show on marquee ticker',
                                  style: GoogleFonts.dmSans(
                                      fontSize: 10.5, color: AppTheme.muted)),
                              value: pinnedVal,
                              activeColor: AppTheme.greenDark,
                              onChanged: (val) =>
                                  setModalState(() => pinnedVal = val),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.notifications_active_rounded,
                                      size: 18, color: AppTheme.greenDark),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'COMMUNITY NOTICE ALERT',
                                      style: GoogleFonts.dmSans(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.ink),
                                    ),
                                  ),
                                  Switch(
                                    value: sendPushVal && !isDraftVal,
                                    activeColor: AppTheme.greenDark,
                                    onChanged: isDraftVal
                                        ? null
                                        : (val) => setModalState(
                                            () => sendPushVal = val),
                                  ),
                                ],
                              ),
                              if (sendPushVal && !isDraftVal) ...[
                                const SizedBox(height: 8),
                                Text('TARGET AUDIENCE',
                                    style: GoogleFonts.dmSans(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.muted)),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: AppTheme.line),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: targetRoleVal,
                                      isExpanded: true,
                                      items: const [
                                        DropdownMenuItem(
                                            value: 'all',
                                            child: Text(
                                                'All Registered Members (Broadcast)')),
                                        DropdownMenuItem(
                                            value: 'Committee',
                                            child: Text(
                                                'Committee Members Only')),
                                        DropdownMenuItem(
                                            value: 'Trustee',
                                            child: Text('Trustees Only')),
                                        DropdownMenuItem(
                                            value: 'Member',
                                            child: Text('General Members Only')),
                                      ],
                                      onChanged: (val) {
                                        if (val != null) {
                                          setModalState(
                                              () => targetRoleVal = val);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Material(
                                color: Colors.transparent,
                                child: CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  title: Text(
                                      'Save as Draft (Do not dispatch notification)',
                                      style: GoogleFonts.dmSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  value: isDraftVal,
                                  activeColor: AppTheme.greenDark,
                                  onChanged: (val) {
                                    setModalState(() {
                                      isDraftVal = val ?? false;
                                      if (isDraftVal) {
                                        sendPushVal = false;
                                        postToFbVal = false;
                                        postToIgVal = false;
                                      }
                                    });
                                  },
                                ),
                              ),
                              if (!isEditing && !isDraftVal) ...[
                                Material(
                                  color: Colors.transparent,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: Text(
                                      'Also post to Facebook Page',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    secondary: const Icon(
                                      Icons.facebook_rounded,
                                      color: Color(0xFF1877F2),
                                      size: 20,
                                    ),
                                    value: postToFbVal,
                                    activeColor: const Color(0xFF1877F2),
                                    onChanged: (val) => setModalState(
                                      () => postToFbVal = val ?? false,
                                    ),
                                  ),
                                ),
                                Material(
                                  color: Colors.transparent,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: Text(
                                      'Also post to Instagram (requires image)',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    secondary: const Icon(
                                      Icons.camera_alt_outlined,
                                      color: Color(0xFFE1306C),
                                      size: 20,
                                    ),
                                    value: postToIgVal,
                                    activeColor: const Color(0xFFE1306C),
                                    onChanged: (val) => setModalState(
                                      () => postToIgVal = val ?? false,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  if (titleCtrl.text.trim().isEmpty) return;
                                  setModalState(() => isSubmitting = true);
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final noticeId = isEditing
                                      ? editingNotice.id
                                      : 'ANN-${DateTime.now().millisecondsSinceEpoch}';
                                  final finalImage = imageList.length > 1
                                      ? jsonEncode(imageList)
                                      : (imageList.isNotEmpty
                                          ? imageList.first
                                          : imageUrlCtrl.text.trim());
                                  final finalPdf = pdfData.isNotEmpty
                                      ? pdfData
                                      : pdfUrlCtrl.text.trim();
                                  final item = AnnouncementItem(
                                    id: noticeId,
                                    title: titleCtrl.text.trim(),
                                    description: descCtrl.text.trim(),
                                    priority: priorityVal,
                                    pinned: pinnedVal,
                                    publishedBy: isEditing &&
                                            editingNotice.publishedBy.isNotEmpty
                                        ? editingNotice.publishedBy
                                        : 'Saurashtra Leuva Patel Samaj Vapi',
                                    publishedDate: isDraftVal
                                        ? 'Draft'
                                        : (isEditing &&
                                                editingNotice
                                                    .publishedDate.isNotEmpty
                                            ? editingNotice.publishedDate
                                            : 'Today'),
                                    attachment: finalPdf,
                                    attachmentName: pdfName,
                                    imageUrl: finalImage,
                                    linkUrl: linkUrlCtrl.text.trim(),
                                  );

                                  if (isEditing) {
                                    await Repository.instance
                                        .adminUpdateAnnouncement(
                                      item,
                                      targetRole: targetRoleVal,
                                      isDraft: isDraftVal,
                                    );
                                  } else {
                                    await Repository.instance
                                        .adminBroadcastAnnouncement(
                                      item,
                                      targetRole: targetRoleVal,
                                      isDraft: isDraftVal,
                                      postToFacebook: postToFbVal,
                                      postToInstagram: postToIgVal,
                                    );
                                  }

                                  if (ctx.mounted) {
                                    Navigator.of(ctx).pop();
                                  }
                                  onSaved?.call();
                                  if (!context.mounted) return;
                                  showGlassAlertWithMessenger(
                                    messenger,
                                    isEditing
                                        ? 'Notice updated successfully!'
                                        : (isDraftVal
                                            ? 'Notice saved as Draft.'
                                            : 'Notice published live to Samaj notice board!'),
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDraftVal
                                ? AppTheme.muted
                                : AppTheme.greenDark,
                            foregroundColor: AppTheme.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  isEditing
                                      ? 'Save Notice Changes'
                                      : (isDraftVal
                                          ? 'Save Notice as Draft'
                                          : 'Publish & Broadcast Notice'),
                                  style: GoogleFonts.dmSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}