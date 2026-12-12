import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neetora/widgets/otp_entry.dart';

void main() {
  test('the mobile box keeps ten digits starting 6 to 9', () {
    expect(mobileDigits('98765 43210'), '9876543210');
    expect(mobileDigits('+91 98765-43210'), '9876543210');
    expect(mobileDigits('09876543210'), '9876543210');
    expect(mobileDigits('919876543210'), '9876543210');
    expect(mobileDigits('0'), '');
    expect(mobileDigits('5'), '');
    expect(mobileDigits('12345'), '');
    expect(mobileDigits('abc'), '');
    // An eleventh key on a full box changes nothing.
    expect(mobileDigits('98765432101', '9876543210'), '9876543210');
  });

  test('typing 21 digits one at a time leaves the first ten', () {
    final f = MobileDigitsFormatter();
    var v = TextEditingValue.empty;
    for (final ch in '987654321098765432109'.split('')) {
      final next = v.text + ch;
      v = f.formatEditUpdate(v, TextEditingValue(text: next, selection: TextSelection.collapsed(offset: next.length)));
    }
    expect(v.text, '9876543210');
  });
}
