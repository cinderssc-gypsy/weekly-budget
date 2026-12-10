const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysLong = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December'
];

/// 1 = Monday … 7 = Sunday
String weekdayShort(int weekday) => _weekdays[weekday - 1];
String weekdayLong(int weekday) => _weekdaysLong[weekday - 1];
String monthShort(int month) => _months[month - 1];
String monthLong(int month) => _monthsLong[month - 1];

/// "Tue 15 Dec"
String formatDay(DateTime d) => '${weekdayShort(d.weekday)} ${d.day} ${monthShort(d.month)}';

/// "£1,234.56", "−£4.20"
String formatPence(int pence) {
  final negative = pence < 0;
  final abs = pence.abs();
  final pounds = abs ~/ 100;
  final p = (abs % 100).toString().padLeft(2, '0');
  final digits = pounds.toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '${negative ? '−' : ''}£$buf.$p';
}

/// Pence as plain editable text: 45000 → "450.00"
String penceToInput(int pence) => (pence / 100).toStringAsFixed(2);

String ordinal(int n) {
  if (n >= 11 && n <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}
