import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/auth/presentation/screens/verify_phone_screen.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _CaptureAuth extends Fake implements FirebaseAuth {
  _CaptureAuth(this.currentUser);

  @override
  final User currentUser;
  final sent = <PhoneCodeSent>[];

  @override
  Future<void> verifyPhoneNumber({
    String? phoneNumber,
    PhoneMultiFactorInfo? multiFactorInfo,
    required PhoneVerificationCompleted verificationCompleted,
    required PhoneVerificationFailed verificationFailed,
    required PhoneCodeSent codeSent,
    required PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    MultiFactorSession? multiFactorSession,
  }) async {
    sent.add(codeSent);
  }
}

void main() {
  testWidgets('a late SMS callback cannot restore the previous attempt', (
    tester,
  ) async {
    final user = _MockUser();
    when(() => user.uid).thenReturn('synthetic-qa');
    when(() => user.emailVerified).thenReturn(true);
    final auth = _CaptureAuth(user);
    await tester.pumpWidget(MaterialApp(home: VerifyPhoneScreen(auth: auth)));
    await tester.enterText(find.byType(TextField), '+15555550123');
    await tester.tap(find.text('Send SMS code'));
    auth.sent.single('first', null);
    await tester.pump();
    expect(find.text('Verify and link phone'), findsOneWidget);

    await tester.tap(find.text('Request a new code'));
    await tester.pump();
    await tester.tap(find.text('Send SMS code'));
    auth.sent.first('late-first', null);
    await tester.pump();
    expect(find.text('Verify and link phone'), findsNothing);
    auth.sent.last('second', null);
    await tester.pump();
    expect(find.text('Verify and link phone'), findsOneWidget);
  });

  testWidgets('invalid number never starts Firebase SMS', (tester) async {
    final auth = _MockAuth();
    final user = _MockUser();
    when(() => auth.currentUser).thenReturn(user);
    when(() => user.uid).thenReturn('synthetic-qa');
    when(() => user.emailVerified).thenReturn(true);
    await tester.pumpWidget(MaterialApp(home: VerifyPhoneScreen(auth: auth)));
    await tester.enterText(find.byType(TextField), '0123456789');
    await tester.tap(find.text('Send SMS code'));
    await tester.pump();
    expect(find.text('Enter a number with its country code.'), findsOneWidget);
  });
}
