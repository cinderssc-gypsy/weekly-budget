// Take-home pay estimate for one pay period, 2026/27 tax year rates.
//
// Sources (checked December 2026):
// - Income tax: personal allowance £12,570, basic rate 20% on the first
//   £37,700 above it, higher 40% up to £125,140, additional 45% (GOV.UK).
// - Scottish income tax 2026/27: starter 19% to £16,537, basic 20% to
//   £29,526, intermediate 21% to £43,662, higher 42% to £75,000,
//   advanced 45% to £125,140, top 48% (GOV.UK).
// - Employee NI: 8% between £242 and £967 a week, 2% above (GOV.UK).
// - Student loans 2026/27: Plan 1 £26,900, Plan 2 £29,385, Plan 4 £33,795,
//   Plan 5 £25,000 at 9%; Postgraduate £21,000 at 6%.
//
// This is a week-by-week estimate (like an emergency "week 1" code): real
// payroll can differ a little because it looks at the whole tax year so far.

import 'models.dart';

class TaxBand {
  const TaxBand(this.width, this.rate);

  /// Annual width of the band in pounds (null = no upper limit).
  final double? width;
  final double rate;
}

const _ukBands = [
  TaxBand(37700, 0.20),
  TaxBand(74870, 0.40),
  TaxBand(null, 0.45),
];

const _scotBands = [
  TaxBand(3967, 0.19),
  TaxBand(12989, 0.20),
  TaxBand(14136, 0.21),
  TaxBand(31338, 0.42),
  TaxBand(50140, 0.45),
  TaxBand(null, 0.48),
];

const niPrimaryThresholdWeekly = 242.0;
const niUpperEarningsLimitWeekly = 967.0;

double studentLoanThreshold(StudentLoanPlan p) => switch (p) {
      StudentLoanPlan.none => 0,
      StudentLoanPlan.plan1 => 26900,
      StudentLoanPlan.plan2 => 29385,
      StudentLoanPlan.plan4 => 33795,
      StudentLoanPlan.plan5 => 25000,
      StudentLoanPlan.postgrad => 21000,
    };

double studentLoanRate(StudentLoanPlan p) => p == StudentLoanPlan.postgrad ? 0.06 : 0.09;

/// A parsed tax code.
class TaxCode {
  const TaxCode({required this.scottish, this.allowance = 0, this.flatRateBand, this.noTax = false});

  final bool scottish;

  /// Yearly tax-free amount in pounds. Negative for K codes (extra taxable pay).
  final double allowance;

  /// BR / D0 / D1…: all pay taxed at one band's rate (0 = basic, 1 = next…).
  final int? flatRateBand;
  final bool noTax;

  List<TaxBand> get bands => scottish ? _scotBands : _ukBands;
}

/// Reads codes like 1257L, S1257L, C1257L, BR, D0, NT, 0T, K475, 1257L W1.
/// Returns null if it doesn't look like a tax code.
TaxCode? parseTaxCode(String raw, {bool scotland = false}) {
  var c = raw.toUpperCase().replaceAll(RegExp(r'\s'), '');
  c = c.replaceAll(RegExp(r'(W1|M1|X)$'), '');
  var scottish = scotland;
  if (c.startsWith('S')) {
    scottish = true;
    c = c.substring(1);
  } else if (c.startsWith('C')) {
    scottish = false;
    c = c.substring(1);
  }
  if (c == 'NT') return TaxCode(scottish: scottish, noTax: true);
  if (c == 'BR') return TaxCode(scottish: scottish, flatRateBand: scottish ? 1 : 0);
  final d = RegExp(r'^D(\d)$').firstMatch(c);
  if (d != null) {
    // UK: D0 = 40%, D1 = 45%. Scotland: D0 = 21%, D1 = 42%, D2 = 45%, D3 = 48%.
    final n = int.parse(d.group(1)!);
    final band = (scottish ? 2 : 1) + n;
    final max = (scottish ? _scotBands : _ukBands).length - 1;
    if (band > max) return null;
    return TaxCode(scottish: scottish, flatRateBand: band);
  }
  final k = RegExp(r'^K(\d+)$').firstMatch(c);
  if (k != null) {
    return TaxCode(scottish: scottish, allowance: -(int.parse(k.group(1)!) * 10.0 + 9));
  }
  if (c == '0T') return TaxCode(scottish: scottish, allowance: 0);
  final std = RegExp(r'^(\d+)[LMNT]$').firstMatch(c);
  if (std != null) {
    return TaxCode(scottish: scottish, allowance: int.parse(std.group(1)!) * 10.0 + 9);
  }
  return null;
}

class PayInput {
  const PayInput({
    required this.hours,
    required this.hourlyRatePence,
    this.overtimeHours = 0,
    this.overtimeMultiplier = 1.5,
    this.extraPence = 0,
    required this.taxCode,
    this.pensionPercent = 0,
    this.studentLoans = const [],
    this.weeksInPeriod = 1,
  });

  final double hours;
  final int hourlyRatePence;
  final double overtimeHours;
  final double overtimeMultiplier;

  /// Bonus, holiday pay, shift allowance…
  final int extraPence;
  final TaxCode taxCode;

  /// Employee pension contribution, taken before tax ("net pay arrangement").
  final double pensionPercent;
  final List<StudentLoanPlan> studentLoans;

  /// 1 weekly, 2 fortnightly, 4 four-weekly.
  final int weeksInPeriod;
}

class PayResult {
  const PayResult({
    required this.grossPence,
    required this.pensionPence,
    required this.taxPence,
    required this.niPence,
    required this.studentLoanPence,
  });

  final int grossPence;
  final int pensionPence;
  final int taxPence;
  final int niPence;
  final int studentLoanPence;

  int get takeHomePence => grossPence - pensionPence - taxPence - niPence - studentLoanPence;
}

PayResult calculatePay(PayInput i) {
  final weeks = i.weeksInPeriod;
  final periodsPerYear = 52 / weeks;

  final basic = i.hours * i.hourlyRatePence;
  final overtime = i.overtimeHours * i.hourlyRatePence * i.overtimeMultiplier;
  final grossPence = (basic + overtime).round() + i.extraPence;
  final gross = grossPence / 100;

  final pension = (gross * i.pensionPercent / 100 * 100).floor() / 100;

  // Income tax
  var tax = 0.0;
  final code = i.taxCode;
  final taxablePay = gross - pension;
  if (!code.noTax && taxablePay > 0) {
    if (code.flatRateBand != null) {
      tax = taxablePay * code.bands[code.flatRateBand!].rate;
    } else {
      var taxable = taxablePay - code.allowance / periodsPerYear;
      for (final band in code.bands) {
        if (taxable <= 0) break;
        final width = band.width == null ? taxable : band.width! / periodsPerYear;
        final inBand = taxable < width ? taxable : width;
        tax += inBand * band.rate;
        taxable -= inBand;
      }
    }
  }

  // National Insurance (on gross pay; pension doesn't reduce it here)
  final pt = niPrimaryThresholdWeekly * weeks;
  final uel = niUpperEarningsLimitWeekly * weeks;
  var ni = 0.0;
  if (gross > pt) {
    ni += ((gross < uel ? gross : uel) - pt) * 0.08;
    if (gross > uel) ni += (gross - uel) * 0.02;
  }

  // Student loans: rounded down to whole pounds, as payroll does
  var sl = 0;
  for (final p in i.studentLoans) {
    if (p == StudentLoanPlan.none) continue;
    final threshold = studentLoanThreshold(p) / periodsPerYear;
    if (gross > threshold) sl += ((gross - threshold) * studentLoanRate(p)).floor() * 100;
  }

  int pence(double pounds) => (pounds * 100 + 1e-6).floor();

  return PayResult(
    grossPence: grossPence,
    pensionPence: pence(pension),
    taxPence: pence(tax),
    niPence: pence(ni),
    studentLoanPence: sl,
  );
}
