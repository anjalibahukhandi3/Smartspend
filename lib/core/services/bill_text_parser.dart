/// What an amount on a bill represents.
enum AmountKind {
  total('Total'),
  subtotal('Subtotal'),
  tax('Tax'),
  service('Service'),
  tip('Tip'),
  discount('Discount'),
  tendered('Paid'),
  change('Change'),
  other('Amount');

  final String label;
  const AmountKind(this.label);
}

/// One amount candidate read from a bill, with a confidence score, its
/// detected role and the source line it came from so the user can see
/// what matched.
class AmountCandidate {
  final double value;
  final String sourceLine;
  final int score;
  final AmountKind kind;

  const AmountCandidate({
    required this.value,
    required this.sourceLine,
    required this.score,
    this.kind = AmountKind.other,
  });
}

/// Structured reading of a bill: each recognised line amount plus the
/// resolved total. [totalVerified] is true when the total matches
/// subtotal + tax + service + tip − discount, i.e. the bill adds up.
class BillBreakdown {
  final double? total;
  final double? subtotal;
  final double? tax;
  final double? service;
  final double? tip;
  final double? discount;
  final double? tendered;
  final double? change;
  final bool totalVerified;

  /// Ranked candidates, best (the total) first.
  final List<AmountCandidate> candidates;

  const BillBreakdown({
    this.total,
    this.subtotal,
    this.tax,
    this.service,
    this.tip,
    this.discount,
    this.tendered,
    this.change,
    this.totalVerified = false,
    this.candidates = const [],
  });
}

class _Entry {
  final AmountKind kind;
  final double value;
  final String line;
  final bool strong; // "grand total", "net payable" …
  _Entry(this.kind, this.value, this.line, {this.strong = false});
}

/// Extracts amount candidates from raw OCR text of a receipt or bill.
///
/// Receipt OCR is noisy — totals sit next to taxes, quantities, dates
/// and card numbers — so instead of trusting a single number this
/// returns a ranked list. The scanner UI lets the user pick one (or
/// type an amount by hand) before anything is saved, which is what
/// keeps a misread receipt from silently turning into a wrong expense.
class BillTextParser {
  BillTextParser._();

  // Upper sanity cap for a single line item — anything bigger is noise.
  static const double _maxAmount = 5000000;

  // Lines containing any of these are shop/metadata noise (phone, order
  // numbers …) and never carry a money amount.
  static final _noiseLine = RegExp(
    r'\b(?:serial|s\.?no|invoice\s*(?:no|#)|bill\s*(?:no|#)|order\s*(?:no|#)|'
    r'customer|waiter|table|phone|tel|mobile|cell|ntn|strn|pos\s*id|'
    r'token|www|thank|cashier|counter|terminal|ref(?:erence)?\s*(?:no|#)?)\b',
  );

  // "Total items: 3", "Qty 2" — counts, not money.
  static final _countLine = RegExp(r'\b(?:qty|quantity|items?|pcs|count|no\.?\s*of)\b');

  static final _subtotalRe = RegExp(r'\bsub\s*-?\s*total\b|\bsubtotal\b|\bgross\s+(?:total|amount)\b');
  static final _changeRe = RegExp(r'\bchange\b|\bbalance\s+(?:return(?:ed)?|refund)\b|\breturn(?:ed)?\b');
  static final _tenderedRe = RegExp(r'\b(?:cash|tender(?:ed)?|received|paid|card|visa|master\s*card|jazz\s*cash|easypaisa)\b');
  static final _discountRe = RegExp(r'\b(?:discount|disc|promo|coupon|voucher|savings?|less)\b');
  static final _serviceRe = RegExp(r'\bservice\b|\bs\.?\s*c(?:harge|hg)?\b|\bdelivery\b');
  static final _tipRe = RegExp(r'\b(?:tip|gratuity)\b');
  static final _taxRe = RegExp(r'\b(?:tax|gst|vat|fed|pst|sst|ist|excise|levy)\b');
  static final _totalRe = RegExp(r'\b(?:total|payable|due|net\s+amount|bill\s+amount|amount)\b');
  static final _inclusiveRe = RegExp(r'\b(?:incl|inclusive|including|inc|with|after|w/)\b');

  // Money-shaped number: South Asian (1,23,456), Western (1,234,567) and
  // space-grouped values, optional 1–2 decimals.
  static final _amountRe = RegExp(
    r'(?:^|[^\d.,])((?:\d{1,3}(?: \d{3})+|\d{1,2}(?:,\d{2})*,\d{3}|\d{1,8}(?:,\d{3})*|\d{1,8})(?:\.\d{1,2})?)(?![\d,])',
  );

  // Some Android OCR results contain Arabic-Indic digits on otherwise
  // Latin receipts. Normalize these before parsing prices.
  static const _digitMap = <String, String>{
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
  };

  // Line prefixes that strongly indicate the final amount.
  static const _strongTotalWords = <String>[
    'grand total',
    'net payable',
    'net amount',
    'amount due',
    'total due',
    'balance due',
    'total payable',
    'amount payable',
    'total amount',
  ];

  // Currency markers — a number next to one of these is much more
  // likely to be money than, say, a table number.
  static const _currencyMarkers = <String>[
    'rs',
    'pkr',
    'rupee',
    'rupees',
    '/-',
    '₨',
    '\$',
  ];

  // Merchant → category hints, applied to the OCR text so the parsed
  // expense lands in the right category without extra taps.
  static const _merchantHints = <String, String>{
    'kfc': 'food',
    'mcdonald': 'food',
    'subway': 'food',
    'pizza': 'food',
    'canteen': 'food',
    'cafe': 'food',
    'coffee': 'food',
    'kitchen': 'food',
    'bakery': 'food',
    'burger': 'food',
    'chicken': 'food',
    'uber': 'transport',
    'careem': 'transport',
    'bykea': 'transport',
    'daewoo': 'transport',
    'petrol': 'transport',
    'fuel': 'transport',
    'shell': 'transport',
    'metro bus': 'transport',
    'imtiaz': 'groceries',
    'carrefour': 'groceries',
    'naheed': 'groceries',
    'alfatah': 'groceries',
    'al-fatah': 'groceries',
    'mart': 'groceries',
    'supermarket': 'groceries',
    'grocery': 'groceries',
    'store': 'groceries',
    'k-electric': 'bills',
    'ssgc': 'bills',
    'electric': 'bills',
    'gas bill': 'bills',
    'water board': 'bills',
    'sui': 'bills',
    'nayatel': 'internet',
    'ptcl': 'internet',
    'transworld': 'internet',
    'stormfiber': 'internet',
    'fiber': 'internet',
    'netflix': 'entertainment',
    'cinepax': 'entertainment',
    'cinema': 'entertainment',
    'arena': 'entertainment',
    'daraz': 'shopping',
    'servis': 'shopping',
    'staples': 'shopping',
    'outfitters': 'shopping',
  };

  // Words that mark a header/noise line — skipped when picking a title.
  static const _skipTitleWords = <String>[
    'total',
    'tax',
    'receipt',
    'invoice',
    'bill',
    'date',
    'time',
    'cash',
    'card',
    'change',
    'customer',
    'table',
    'amount',
    'address',
    'phone',
    'www',
    'gst',
    'vat',
    'order',
    'qty',
    'thank',
    'welcome',
    'server',
    'guest',
    'token',
    'fbr',
    'prc',
    'pos',
  ];

  /// Ranked amount candidates, best (the resolved total) first, each
  /// tagged with its role on the bill.
  static List<AmountCandidate> candidates(String rawText) =>
      analyze(rawText).candidates;

  /// Classifies a lowercased line by what its amount represents, or null
  /// when the line carries no recognised label.
  static AmountKind? _classify(String l) {
    final strong = _strongTotalWords.any(l.contains);
    if (strong) return AmountKind.total;
    if (_subtotalRe.hasMatch(l)) return AmountKind.subtotal;
    final hasTotal = _totalRe.hasMatch(l);
    if (_changeRe.hasMatch(l) && !hasTotal) return AmountKind.change;
    if (_discountRe.hasMatch(l)) return AmountKind.discount;
    if (_tipRe.hasMatch(l)) return AmountKind.tip;
    if (_taxRe.hasMatch(l)) {
      // "Total incl. GST" is the total; "Total Tax" / "GST" is tax.
      return hasTotal && _inclusiveRe.hasMatch(l) ? AmountKind.total : AmountKind.tax;
    }
    if (_serviceRe.hasMatch(l) && !hasTotal) return AmountKind.service;
    if (_tenderedRe.hasMatch(l)) {
      // "Cash total" / "Total paid" still name the bill total.
      return hasTotal ? AmountKind.total : AmountKind.tendered;
    }
    if (hasTotal) return AmountKind.total;
    return null;
  }

  /// Money amounts on a line, with dates and percentages removed.
  static List<(double, bool)> _amountsIn(String line) {
    final cleaned = line
        .replaceAll(RegExp(r'\d{1,4}[-/.]\d{1,2}[-/.]\d{2,4}'), ' ')
        .replaceAll(RegExp(r'\d{1,2}:\d{2}(?::\d{2})?'), ' ')
        .replaceAll(RegExp(r'\d+(?:[.,]\d+)?\s*%'), ' ')
        .replaceAll(RegExp(r'@\s*\d+(?:\.\d+)?'), ' ');
    final out = <(double, bool)>[];
    for (final m in _amountRe.allMatches(cleaned)) {
      final raw = m.group(1)!;
      final v = double.tryParse(raw.replaceAll(',', '').replaceAll(' ', ''));
      if (v == null || v < 1 || v > _maxAmount) continue;
      out.add((v, raw.contains('.')));
    }
    return out;
  }

  static bool _isAmountOnly(String l) =>
      RegExp(r'^[\s:=\-]*(?:rs\.?|pkr|₨|\$)?[\s.:]*[\d,. ]+(?:/-)?\s*$').hasMatch(l);

  static bool _near(double a, double b) =>
      (a - b).abs() <= (b.abs() * 0.01).clamp(1.0, double.infinity);

  /// Full structured reading of the bill. Detects every amount, labels
  /// it (subtotal, tax, discount …), and resolves the payable total —
  /// cross-checked against the bill's own arithmetic.
  static BillBreakdown analyze(String rawText) {
    final original = rawText.split('\n');
    final lines =
        original.map((l) => _normalizeDigits(l).toLowerCase().trim()).toList();
    final entries = <_Entry>[];
    final loose = <double, AmountCandidate>{}; // unlabelled amounts
    final consumed = <int>{};

    for (var i = 0; i < lines.length; i++) {
      if (consumed.contains(i)) continue;
      final line = lines[i];
      if (line.length < 2) continue;
      final kind = _classify(line);
      final strong = _strongTotalWords.any(line.contains);
      if (kind == null && _noiseLine.hasMatch(line)) continue;

      final amounts = _amountsIn(line);
      // "Total items: 3" / item-table header — a count, not money.
      if ((kind == null || (kind == AmountKind.total && !strong)) &&
          _countLine.hasMatch(line) &&
          !_currencyMarkers.any(line.contains) &&
          (amounts.isEmpty || (!amounts.last.$2 && amounts.last.$1 < 100))) {
        continue;
      }
      if (kind != null && amounts.isNotEmpty) {
        // Right-most number is the value; earlier ones are qty/rate.
        entries.add(_Entry(kind, amounts.last.$1, original[i].trim(), strong: strong));
        continue;
      }

      if (kind != null) {
        // OCR split the label from its value. ML Kit often reads a
        // receipt column-wise: "Subtotal / Tax / Total" then "100 / 17 /
        // 117". Pair a run of label-only lines with the run of
        // amount-only lines that follows, in order.
        final labels = <int>[i];
        var j = i + 1;
        while (j < lines.length &&
            _classify(lines[j]) != null &&
            _amountsIn(lines[j]).isEmpty) {
          labels.add(j++);
        }
        // When the whole price column follows, item prices come first and
        // the summary values are its last entries.
        final run = <int>[];
        while (j < lines.length && (lines[j].isEmpty || _isAmountOnly(lines[j]))) {
          if (lines[j].isNotEmpty && _amountsIn(lines[j]).isNotEmpty) run.add(j);
          j++;
        }
        final values = run.length > labels.length
            ? run.sublist(run.length - labels.length)
            : run;
        for (var k = 0; k < values.length; k++) {
          final li = labels[k];
          entries.add(_Entry(
            _classify(lines[li])!,
            _amountsIn(lines[values[k]]).last.$1,
            '${original[li].trim()} ${original[values[k]].trim()}',
            strong: _strongTotalWords.any(lines[li].contains),
          ));
          consumed..add(li)..add(values[k]);
        }
        continue;
      }

      // Unlabelled amounts (line items, stray numbers): keep a light
      // score so they still work as a fallback when nothing is labelled.
      var score = _currencyMarkers.any(line.contains) ? 30 : 0;
      if (score == 0 && i > 0 && _currencyMarkers.any(lines[i - 1].contains)) score = 20;
      if (score == 0 && i + 1 < lines.length && _currencyMarkers.any(lines[i + 1].contains)) score = 20;
      for (final (v, dec) in amounts) {
        final s = score + (dec ? 5 : 0);
        if ((loose[v]?.score ?? -1) < s) {
          loose[v] = AmountCandidate(value: v, sourceLine: original[i].trim(), score: s);
        }
      }
    }

    double? sumOf(AmountKind k) {
      final vs = entries.where((e) => e.kind == k).map((e) => e.value).toSet();
      return vs.isEmpty ? null : vs.reduce((a, b) => a + b);
    }

    double? maxOf(AmountKind k) {
      final vs = entries.where((e) => e.kind == k).map((e) => e.value);
      return vs.isEmpty ? null : vs.reduce((a, b) => a > b ? a : b);
    }

    final subtotal = maxOf(AmountKind.subtotal);
    final tax = sumOf(AmountKind.tax);
    final service = sumOf(AmountKind.service);
    final tip = sumOf(AmountKind.tip);
    final discount = sumOf(AmountKind.discount);
    final tendered = maxOf(AmountKind.tendered);
    final change = maxOf(AmountKind.change);

    final computed = subtotal == null
        ? null
        : subtotal + (tax ?? 0) + (service ?? 0) + (tip ?? 0) - (discount ?? 0);

    // ── Resolve the payable total ──
    final totals = entries.where((e) => e.kind == AmountKind.total).toList();
    double? total;
    var verified = false;
    if (totals.isNotEmpty) {
      final match = computed == null
          ? null
          : totals.where((e) => _near(e.value, computed)).firstOrNull;
      if (match != null) {
        total = match.value;
        verified = true;
      } else {
        // Prefer "grand total / net payable", then the largest total that
        // is not below the subtotal (a misread digit often shrinks it).
        final pool = totals.where((e) => subtotal == null || e.value >= subtotal).toList();
        final ranked = (pool.isEmpty ? totals : pool)
          ..sort((a, b) {
            if (a.strong != b.strong) return a.strong ? -1 : 1;
            return b.value.compareTo(a.value);
          });
        total = ranked.first.value;
        // Total read but nothing to check it against except paid − change.
        if (tendered != null && change != null && _near(tendered - change, total)) {
          verified = true;
        }
      }
    } else if (computed != null) {
      total = computed;
    } else if (tendered != null && change != null && tendered > change) {
      total = tendered - change;
      verified = true;
    }

    // ── Ranked candidate list ──
    const rank = {
      AmountKind.total: 900,
      AmountKind.subtotal: 700,
      AmountKind.tax: 600,
      AmountKind.service: 590,
      AmountKind.tip: 580,
      AmountKind.discount: 570,
      AmountKind.tendered: 500,
      AmountKind.change: 490,
    };
    final byValue = <double, AmountCandidate>{};
    void put(AmountCandidate c) {
      final cur = byValue[c.value];
      if (cur == null || c.score > cur.score) byValue[c.value] = c;
    }

    if (total != null) {
      final src = totals.where((e) => e.value == total).firstOrNull?.line ??
          (computed != null && total == computed
              ? 'Subtotal + charges − discount'
              : 'Paid − change');
      put(AmountCandidate(value: total, sourceLine: src, score: 1000, kind: AmountKind.total));
    }
    for (final e in entries) {
      if (e.kind == AmountKind.total && e.value != total) {
        put(AmountCandidate(value: e.value, sourceLine: e.line, score: 800, kind: AmountKind.total));
      } else {
        put(AmountCandidate(value: e.value, sourceLine: e.line, score: rank[e.kind] ?? 0, kind: e.kind));
      }
    }
    final looseRanked = loose.values.toList()
      ..sort((a, b) {
        final s = b.score.compareTo(a.score);
        return s != 0 ? s : b.value.compareTo(a.value);
      });
    // Nothing labelled at all → best loose amounts are the only signal.
    for (final c in looseRanked.take(byValue.isEmpty ? 3 : 2)) {
      if (!byValue.containsKey(c.value)) put(c);
    }

    final ranked = byValue.values.toList()
      ..sort((a, b) {
        final s = b.score.compareTo(a.score);
        return s != 0 ? s : b.value.compareTo(a.value);
      });

    return BillBreakdown(
      total: total ?? (ranked.isEmpty ? null : ranked.first.value),
      subtotal: subtotal,
      tax: tax,
      service: service,
      tip: tip,
      discount: discount,
      tendered: tendered,
      change: change,
      totalVerified: verified,
      candidates: ranked.take(8).toList(),
    );
  }

  static String _normalizeDigits(String value) => value.replaceAllMapped(
    RegExp('[${_digitMap.keys.join()}]'),
    (match) => _digitMap[match.group(0)]!,
  );

  /// Reads common receipt dates. Pakistan receipts normally use day-first
  /// formats such as 14/12/2026; ISO year-first dates are also supported.
  static DateTime? receiptDate(String rawText) {
    final text = _normalizeDigits(rawText);
    final iso = RegExp(r'\b(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b');
    final isoMatch = iso.firstMatch(text);
    if (isoMatch != null) {
      final parsed = _validDate(
        int.parse(isoMatch.group(1)!),
        int.parse(isoMatch.group(2)!),
        int.parse(isoMatch.group(3)!),
      );
      if (parsed != null) return parsed;
    }

    final dayFirst = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b');
    for (final match in dayFirst.allMatches(text)) {
      final first = int.parse(match.group(1)!);
      final second = int.parse(match.group(2)!);
      var year = int.parse(match.group(3)!);
      if (year < 100) year += year < 70 ? 2000 : 1900;

      // Prefer day/month, unless the first field cannot be a month.
      final day = first > 12 ? first : (second > 12 ? second : first);
      final month = first > 12 ? second : (second > 12 ? first : second);
      final parsed = _validDate(year, month, day);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static DateTime? _validDate(int year, int month, int day) {
    if (year < 2000 || year > 2100 || month < 1 || month > 12) return null;
    final value = DateTime(year, month, day);
    if (value.year != year || value.month != month || value.day != day) {
      return null;
    }
    return value;
  }

  /// Best guess for the merchant/title: the first clean line with
  /// letters that is not a header keyword.
  static String guessTitle(String rawText) {
    for (final line0 in rawText.split('\n')) {
      final line = line0.trim();
      if (line.length < 3 || line.length > 40) continue;
      final lower = line.toLowerCase();
      if (RegExp(r'^[\d\s./-]+$').hasMatch(lower)) continue;
      if (!RegExp(r'[a-z]').hasMatch(lower)) continue;
      if (_skipTitleWords.any(lower.contains)) continue;
      return line;
    }
    return '';
  }

  /// Category from merchant keywords found anywhere in the OCR text.
  static String guessCategoryId(String rawText) {
    final text = rawText.toLowerCase();
    for (final entry in _merchantHints.entries) {
      if (text.contains(entry.key.toLowerCase())) return entry.value;
    }
    return 'others';
  }
}
