import 'package:flutter_test/flutter_test.dart';
import 'package:titan/tools/amount.dart';

void main() {
  group('parseEurosToCents', () {
    test('reads whole and decimal amounts with either separator', () {
      expect(parseEurosToCents('0'), 0);
      expect(parseEurosToCents('5'), 500);
      expect(parseEurosToCents('5,5'), 550);
      expect(parseEurosToCents('5.50'), 550);
      expect(parseEurosToCents(' 12,05 '), 1205);
    });

    test('reads an amount whose cents are not typed yet', () {
      expect(parseEurosToCents('12,'), 1200);
      expect(parseEurosToCents('0,'), 0);
    });

    test('never loses a cent to floating point', () {
      for (var cents = 0; cents <= 10000; cents++) {
        final text =
            '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';
        expect(parseEurosToCents(text), cents, reason: text);
      }
    });

    test('refuses anything that is not an amount in euros', () {
      for (final text in [
        '',
        ' ',
        ',',
        ',5',
        '-5',
        '+5',
        '1.234',
        '1,2,3',
        '1 000',
        'abc',
        'NaN',
        'Infinity',
        '1e3',
        '99999999999999999999',
      ]) {
        expect(parseEurosToCents(text), isNull, reason: '"$text"');
      }
    });
  });
}
