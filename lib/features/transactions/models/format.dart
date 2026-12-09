const _monthsLong = [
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

String formatDateLong(DateTime d) => '${d.day} ${_monthsLong[d.month - 1]} ${d.year}';

/// Format Rupiah dengan pemisah ribuan titik.
String formatRupiah(int v) {
  final isNegative = v < 0;
  final s = v.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${isNegative ? '-' : ''}Rp $buf';
}
