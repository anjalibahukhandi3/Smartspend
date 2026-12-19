import 'package:flutter_test/flutter_test.dart';
import 'package:spendsmart/core/services/bill_text_parser.dart';

void main() {
  group('BillTextParser.candidates', () {
    test('keeps South Asian comma-grouped totals as one amount', () {
      final candidates = BillTextParser.candidates(
        'Grand Total: Rs. 1,23,456.78',
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.value, 123456.78);
      expect(candidates.single.sourceLine, 'Grand Total: Rs. 1,23,456.78');
    });

    test('continues to parse Western comma-grouped totals', () {
      final candidates = BillTextParser.candidates('Total: Rs. 1,234,567.89');

      expect(candidates, hasLength(1));
      expect(candidates.single.value, 1234567.89);
    });

    test('keeps a total when mobile OCR joins it to the receipt date', () {
      final candidates = BillTextParser.candidates(
        'Date 15/12/2026 Grand Total Rs. 1,234.50',
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.value, 1234.50);
    });

    test('ignores percentage values without discarding the total line', () {
      final candidates = BillTextParser.candidates(
        'Grand Total Rs. 1,000.00 Tax 5%',
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.value, 1000);
    });
  });

  group('BillTextParser.analyze', () {
    test('labels subtotal, tax, discount and verifies the total', () {
      final b = BillTextParser.analyze('''
KFC Gulberg
Zinger Burger   2   1,100.00
Fries               350.00
Sub Total         1,450.00
GST 16%             232.00
Discount            100.00
Grand Total       1,582.00
Cash              2,000.00
Change              418.00
''');
      expect(b.total, 1582);
      expect(b.subtotal, 1450);
      expect(b.tax, 232);
      expect(b.discount, 100);
      expect(b.tendered, 2000);
      expect(b.change, 418);
      expect(b.totalVerified, isTrue);
      expect(b.candidates.first.value, 1582);
      expect(b.candidates.first.kind, AmountKind.total);
    });

    test('pairs a label column with the price column read after it', () {
      final b = BillTextParser.analyze('''
Burger
Shake
Subtotal
Tax
Total
900
300
1200
192
1392
''');
      expect(b.subtotal, 1200);
      expect(b.tax, 192);
      expect(b.total, 1392);
      expect(b.totalVerified, isTrue);
    });

    test('derives the total when no total line was read', () {
      final b = BillTextParser.analyze('Subtotal 1000\nService Charge 50\nGST 160');
      expect(b.total, 1210);
      expect(b.candidates.first.kind, AmountKind.total);
    });

    test('ignores item counts and prefers grand total over subtotal', () {
      final b = BillTextParser.analyze(
        'Total Items: 3\nTotal 2,500\nTax 400\nGrand Total Rs. 2,900',
      );
      expect(b.total, 2900);
      expect(b.candidates.any((c) => c.value == 3), isFalse);
    });

    test('total = paid minus change when no total is printed', () {
      final b = BillTextParser.analyze('Cash 5000\nChange 1250');
      expect(b.total, 3750);
      expect(b.totalVerified, isTrue);
    });
  });
}
