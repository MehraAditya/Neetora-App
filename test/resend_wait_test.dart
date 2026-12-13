import 'package:flutter_test/flutter_test.dart';
import 'package:neetora/widgets/otp_entry.dart';

void main() {
  test('the resend line counts seconds, then minutes, then says the day is used up', () {
    expect(resendWaitText(30), 'Resend code in 30s');
    expect(resendWaitText(59), 'Resend code in 59s');
    expect(resendWaitText(60), 'Resend code in 1:00');
    expect(resendWaitText(119), 'Resend code in 1:59');
    expect(resendWaitText(1800), 'Resend code in 30:00');
    expect(resendWaitText(86400), 'No more codes today. Try again after 24 hours.');
  });
}
