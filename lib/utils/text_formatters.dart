import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Ensures the first character of a name field is capitalized by default.
class FirstLetterUpperCaseFormatter extends TextInputFormatter {
  const FirstLetterUpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final firstChar = text[0];
    final upperFirst = firstChar.toUpperCase();
    if (firstChar == upperFirst || upperFirst.length != firstChar.length) {
      return newValue;
    }

    return newValue.copyWith(
      text: '$upperFirst${text.substring(1)}',
    );
  }
}

/// Parses `YYYY-MM-DD`, `YYYY/MM/DD`, `DD-MM-YYYY`, or `DD/MM/YYYY` into a
/// valid calendar [DateTime] between 1920 and today, or returns `null`.
DateTime? parseFlexibleDate(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  final ymd = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$').firstMatch(text);
  if (ymd != null) {
    return _validCalendarDate(
      int.parse(ymd.group(1)!),
      int.parse(ymd.group(2)!),
      int.parse(ymd.group(3)!),
    );
  }

  final dmy = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$').firstMatch(text);
  if (dmy != null) {
    return _validCalendarDate(
      int.parse(dmy.group(3)!),
      int.parse(dmy.group(2)!),
      int.parse(dmy.group(1)!),
    );
  }

  final compactDmy = RegExp(r'^(\d{2})(\d{2})(\d{4})$').firstMatch(text);
  if (compactDmy != null) {
    return _validCalendarDate(
      int.parse(compactDmy.group(3)!),
      int.parse(compactDmy.group(2)!),
      int.parse(compactDmy.group(1)!),
    );
  }

  return null;
}

DateTime? _validCalendarDate(int year, int month, int day) {
  if (year < 1920 || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }
  final dt = DateTime(year, month, day);
  if (dt.year != year || dt.month != month || dt.day != day) {
    return null;
  }
  if (dt.isAfter(DateTime.now())) {
    return null;
  }
  return dt;
}

/// Formats a [DateTime] as `YYYY-MM-DD`.
String formatIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formats a [DateTime] as `DD-MM-YYYY`.
String formatDmyDate(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString().padLeft(4, '0');
  return '$d-$m-$y';
}

/// Converts any stored date string (`YYYY-MM-DD`, `DD-MM-YYYY`, `DDMMYYYY`,
/// etc.) into `DD-MM-YYYY` for consistent display and editing.
String formatDisplayDob(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final parsed = parseFlexibleDate(trimmed);
  if (parsed != null) return formatDmyDate(parsed);
  return trimmed;
}

/// Opens a themed calendar picker and writes the selected date in `DD-MM-YYYY`
/// format into [controller].
Future<bool> showDobCalendarPicker(
  BuildContext context,
  TextEditingController controller,
) async {
  final initial = parseFlexibleDate(controller.text) ?? DateTime(2000, 1, 1);
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(1920),
    lastDate: DateTime.now(),
    builder: (ctx, child) {
      return Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
            primary: AppTheme.greenDark,
            onPrimary: Colors.white,
            surface: AppTheme.paper,
            onSurface: AppTheme.ink,
          ),
        ),
        child: child!,
      );
    },
  );
  if (picked != null) {
    controller.text = formatDmyDate(picked);
    return true;
  }
  return false;
}

/// Formats numeric birth-date input into `DD-MM-YYYY` so users can type
/// directly from a phone's full numeric keypad without needing a dash key.
class DobInputFormatter extends TextInputFormatter {
  const DobInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    if (raw.isEmpty) return newValue;

    if (RegExp(r'^\d{4}[-/]').hasMatch(raw)) {
      final filtered = raw.replaceAll(RegExp(r'[^0-9\-/]'), '');
      final capped =
          filtered.length > 10 ? filtered.substring(0, 10) : filtered;
      return TextEditingValue(
        text: capped,
        selection: TextSelection.collapsed(offset: capped.length),
      );
    }

    final isDeleting = raw.length < oldValue.text.length;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length > 8 ? digits.substring(0, 8) : digits;

    if (clipped.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final rawCursor = newValue.selection.end.clamp(0, raw.length);
    final digitsBeforeCursor = raw
        .substring(0, rawCursor)
        .replaceAll(RegExp(r'\D'), '')
        .length
        .clamp(0, clipped.length);

    final buf = StringBuffer();
    for (int i = 0; i < clipped.length; i++) {
      if (i == 2 || i == 4) {
        buf.write('-');
      }
      buf.write(clipped[i]);
    }

    final appendDash = !isDeleting &&
        digitsBeforeCursor == clipped.length &&
        (clipped.length == 2 || clipped.length == 4);
    if (appendDash) {
      buf.write('-');
    }

    final formatted = buf.toString();
    int targetOffset = digitsBeforeCursor;
    if (digitsBeforeCursor > 2) targetOffset += 1;
    if (digitsBeforeCursor > 4) targetOffset += 1;
    if (appendDash) targetOffset += 1;
    targetOffset = targetOffset.clamp(0, formatted.length);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: targetOffset),
    );
  }
}
