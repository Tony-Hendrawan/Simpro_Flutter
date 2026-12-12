import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Utilitas pemformatan mata uang Rupiah dan tanggal Indonesia konsisten.
class AppFormatters {
  AppFormatters._();

  static const List<String> _daysId = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _monthsFullId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _monthsShortId = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static final NumberFormat _rupiahFull = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String rupiah(num? value) {
    if (value == null) return '-';
    return _rupiahFull.format(value);
  }

  /// Mengubah angka nominal menjadi teks terbilang bahasa Indonesia yang mudah dibaca,
  /// contoh: `4850000000` -> `Empat miliar delapan ratus lima puluh juta rupiah`.
  static String rupiahTerbilang(num? value) {
    if (value == null) return '';
    final n = value.round();
    if (n == 0) return 'Nol rupiah';
    final prefix = n < 0 ? 'Minus ' : '';
    final words = _terbilangInt(n.abs()).trim();
    if (words.isEmpty) return '';
    final raw = '$prefix$words rupiah';
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }

  static String _terbilangInt(int n) {
    const satuan = [
      '',
      'satu',
      'dua',
      'tiga',
      'empat',
      'lima',
      'enam',
      'tujuh',
      'delapan',
      'sembilan',
      'sepuluh',
      'sebelas',
    ];
    if (n < 12) return satuan[n];
    if (n < 20) return '${_terbilangInt(n - 10)} belas';
    if (n < 100) {
      final puluhan = _terbilangInt(n ~/ 10);
      final sisa = n % 10;
      return sisa == 0 ? '$puluhan puluh' : '$puluhan puluh ${_terbilangInt(sisa)}';
    }
    if (n < 200) {
      final sisa = n - 100;
      return sisa == 0 ? 'seratus' : 'seratus ${_terbilangInt(sisa)}';
    }
    if (n < 1000) {
      final ratusan = _terbilangInt(n ~/ 100);
      final sisa = n % 100;
      return sisa == 0 ? '$ratusan ratus' : '$ratusan ratus ${_terbilangInt(sisa)}';
    }
    if (n < 2000) {
      final sisa = n - 1000;
      return sisa == 0 ? 'seribu' : 'seribu ${_terbilangInt(sisa)}';
    }
    if (n < 1000000) {
      final ribuan = _terbilangInt(n ~/ 1000);
      final sisa = n % 1000;
      return sisa == 0 ? '$ribuan ribu' : '$ribuan ribu ${_terbilangInt(sisa)}';
    }
    if (n < 1000000000) {
      final jutaan = _terbilangInt(n ~/ 1000000);
      final sisa = n % 1000000;
      return sisa == 0 ? '$jutaan juta' : '$jutaan juta ${_terbilangInt(sisa)}';
    }
    if (n < 1000000000000) {
      final miliaran = _terbilangInt(n ~/ 1000000000);
      final sisa = n % 1000000000;
      return sisa == 0
          ? '$miliaran miliar'
          : '$miliaran miliar ${_terbilangInt(sisa)}';
    }
    final triliunan = _terbilangInt(n ~/ 1000000000000);
    final sisa = n % 1000000000000;
    return sisa == 0
        ? '$triliunan triliun'
        : '$triliunan triliun ${_terbilangInt(sisa)}';
  }

  static String rupiahCompact(num? value) {
    if (value == null) return '-';
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    if (abs >= 1000000000) {
      final num m = abs / 1000000000;
      return '${sign}Rp ${m.toStringAsFixed(m % 1 == 0 ? 0 : 1).replaceAll('.', ',')} M';
    }
    if (abs >= 1000000) {
      final num jt = abs / 1000000;
      return '${sign}Rp ${jt.toStringAsFixed(jt % 1 == 0 ? 0 : 1).replaceAll('.', ',')} Jt';
    }
    return rupiah(value);
  }

  static String number(num? value) {
    if (value == null) return '0';
    return NumberFormat.decimalPattern('id_ID').format(value);
  }

  static String dateShort(String? isoOrDate) {
    if (isoOrDate == null || isoOrDate.trim().isEmpty) return '-';
    final dt = DateTime.tryParse(isoOrDate.trim());
    if (dt == null) return isoOrDate;
    final local = dt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final mon = _monthsShortId[local.month - 1];
    return '$day $mon ${local.year}';
  }

  static String dateTimeShort(DateTime? dt) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final mon = _monthsShortId[local.month - 1];
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$day $mon ${local.year}, $hh:$mm';
  }

  /// Format tanggal lengkap Indonesia tanpa bergantung pada inisialisasi locale eksternal,
  /// contoh: `Sabtu, 28 November 2026`.
  static String dateFullWithDay(DateTime dt) {
    final local = dt.toLocal();
    final dayName = _daysId[local.weekday - 1];
    final monthName = _monthsFullId[local.month - 1];
    return '$dayName, ${local.day} $monthName ${local.year}';
  }

  static String dateTimeIso(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '-';
    final dt = DateTime.tryParse(iso.trim());
    if (dt == null) return iso;
    return dateTimeShort(dt);
  }

  /// Ekstrak seluruh digit angka (0-9) menjadi bilangan bulat aman.
  static int digitsOnlyInt(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  /// Format bilangan dengan titik pemisah ribuan setiap 3 digit tanpa simbol mata uang.
  static String formatThousandDots(num? value) {
    if (value == null) return '0';
    return RupiahInputFormatter.formatDigits(value.round().abs().toString());
  }

  /// Format objek [DateTime] ke format Indonesia `HH/BB/TTTT`.
  static String formatIndoDate(DateTime dt) {
    final local = dt.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString().padLeft(4, '0');
    return '$dd/$mm/$yyyy';
  }

  /// Format objek [DateTime] ke format API ISO `YYYY-MM-DD`.
  static String formatIsoDate(DateTime dt) {
    final local = dt.toLocal();
    final yyyy = local.year.toString().padLeft(4, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final dd = local.day.toString().padLeft(2, '0');
    return '$yyyy-$mm-$dd';
  }

  /// Validasi dan parse string tanggal Indonesia `HH/BB/TTTT` (kalender ketat).
  static DateTime? parseIndoDate(String raw) {
    final trimmed = raw.trim();
    final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(trimmed);
    if (m == null) return null;
    final day = int.tryParse(m.group(1)!);
    final month = int.tryParse(m.group(2)!);
    final year = int.tryParse(m.group(3)!);
    if (day == null || month == null || year == null) return null;
    if (year < 1900 || year > 2100 || month < 1 || month > 12 || day < 1) {
      return null;
    }
    final dt = DateTime(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return dt;
  }

  /// Konversi string ISO-8601 (`YYYY-MM-DD`) atau `HH/BB/TTTT` ke format `HH/BB/TTTT`.
  static String isoToIndoDate(String? raw, {DateTime? fallback}) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isNotEmpty) {
      final alreadyIndo = parseIndoDate(trimmed);
      if (alreadyIndo != null) return formatIndoDate(alreadyIndo);
      final parsed = DateTime.tryParse(trimmed);
      if (parsed != null) return formatIndoDate(parsed);
      final isoMatch =
          RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(trimmed);
      if (isoMatch != null) {
        final y = int.parse(isoMatch.group(1)!);
        final m = int.parse(isoMatch.group(2)!);
        final d = int.parse(isoMatch.group(3)!);
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) {
          return formatIndoDate(dt);
        }
      }
    }
    return formatIndoDate(fallback ?? DateTime.now());
  }
}

({String digits, int digitsBeforeCursor}) _extractDigitsForMaskedEdit(
  TextEditingValue oldValue,
  TextEditingValue newValue, {
  required String separator,
  required int maxDigits,
}) {
  var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
  final extent = newValue.selection.extentOffset.clamp(0, newValue.text.length);
  var digitsBeforeCursor = newValue.text
      .substring(0, extent)
      .replaceAll(RegExp(r'[^0-9]'), '')
      .length;

  final isSingleCharDelete =
      newValue.text.length == oldValue.text.length - 1 &&
          newValue.selection.isCollapsed &&
          oldValue.selection.isCollapsed;
  if (isSingleCharDelete) {
    final deletedIdx = newValue.selection.baseOffset;
    final oldDigits = oldValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (deletedIdx >= 0 &&
        deletedIdx < oldValue.text.length &&
        oldValue.text[deletedIdx] == separator &&
        digits == oldDigits &&
        digitsBeforeCursor > 0) {
      digits = digits.substring(0, digitsBeforeCursor - 1) +
          digits.substring(digitsBeforeCursor);
      digitsBeforeCursor -= 1;
    }
  }

  if (digits.length > maxDigits) {
    digits = digits.substring(0, maxDigits);
  }
  digitsBeforeCursor = digitsBeforeCursor.clamp(0, digits.length);
  return (digits: digits, digitsBeforeCursor: digitsBeforeCursor);
}

int _cursorOffsetForDigits(String formatted, int digitsBeforeCursor) {
  if (digitsBeforeCursor <= 0) return 0;
  var seen = 0;
  for (var i = 0; i < formatted.length; i++) {
    final code = formatted.codeUnitAt(i);
    if (code >= 48 && code <= 57) {
      seen++;
      if (seen == digitsBeforeCursor) {
        return i + 1;
      }
    }
  }
  return formatted.length;
}

/// Formatter input nominal Rupiah: hanya menerima angka dan otomatis menambahkan
/// pemisah titik setiap 3 digit dari kanan (misal: `250.000.000`).
class RupiahInputFormatter extends TextInputFormatter {
  final int maxDigits;

  const RupiahInputFormatter({this.maxDigits = 15});

  static String formatDigits(String rawDigits) {
    var clean = rawDigits.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.isEmpty) return '';
    clean = clean.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    return clean.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final extracted = _extractDigitsForMaskedEdit(
      oldValue,
      newValue,
      separator: '.',
      maxDigits: maxDigits,
    );
    var digits = extracted.digits;
    var digitsBeforeCursor = extracted.digitsBeforeCursor;

    var strippedZeros = 0;
    while (digits.length > 1 && digits.startsWith('0')) {
      digits = digits.substring(1);
      strippedZeros++;
    }
    digitsBeforeCursor = (digitsBeforeCursor - strippedZeros).clamp(
      0,
      digits.length,
    );

    final formatted = formatDigits(digits);
    final cursor = _cursorOffsetForDigits(formatted, digitsBeforeCursor);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}

/// Formatter input tanggal Indonesia `HH/BB/TTTT` yang memblokir semua karakter
/// selain angka dan menyisipkan garis miring `/` secara otomatis.
class IndonesianDateInputFormatter extends TextInputFormatter {
  const IndonesianDateInputFormatter();

  static String formatDigits(String rawDigits) {
    final digits = rawDigits.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final capped = digits.length > 8 ? digits.substring(0, 8) : digits;
    if (capped.length <= 2) return capped;
    if (capped.length <= 4) {
      return '${capped.substring(0, 2)}/${capped.substring(2)}';
    }
    return '${capped.substring(0, 2)}/${capped.substring(2, 4)}/${capped.substring(4)}';
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final extracted = _extractDigitsForMaskedEdit(
      oldValue,
      newValue,
      separator: '/',
      maxDigits: 8,
    );
    final formatted = formatDigits(extracted.digits);
    final cursor = _cursorOffsetForDigits(
      formatted,
      extracted.digitsBeforeCursor,
    );
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}
