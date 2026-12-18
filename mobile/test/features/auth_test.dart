import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:roselah_finds/core/network/api_exception.dart';
import 'package:roselah_finds/features/authentication/auth_screens.dart';
import 'package:roselah_finds/providers/core_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  testWidgets('login validates fields before calling the API', (tester) async {
    await pumpScreen(tester, const LoginScreen());
    await tester.tap(find.text('Sign In'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('login shows the server error under the field', (tester) async {
    await pumpScreen(tester, const LoginScreen());
    final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    final auth = container.read(authServiceProvider) as MockAuthService;
    when(() => auth.login(any(), any())).thenThrow(ApiException('The given data was invalid.', statusCode: 422, fieldErrors: {
      'email': ['These credentials do not match our records.'],
    }));

    await tester.enterText(find.byType(TextFormField).at(0), 'nakato@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrongpass1');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('These credentials do not match our records.'), findsOneWidget);
    verify(() => auth.login('nakato@example.com', 'wrongpass1')).called(1);
  });

  testWidgets('successful login returns to the page the customer came from', (tester) async {
    await pumpScreen(tester, const LoginScreen(from: '/cart'));
    final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    final auth = container.read(authServiceProvider) as MockAuthService;
    when(() => auth.login(any(), any())).thenAnswer((_) async => testUser);

    await tester.enterText(find.byType(TextFormField).at(0), 'nakato@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('route:/cart'), findsOneWidget);
  });

  testWidgets('register requires accepting the terms', (tester) async {
    await pumpScreen(tester, const RegisterScreen());
    await tester.enterText(find.byType(TextFormField).at(0), 'Nakato Sarah');
    await tester.enterText(find.byType(TextFormField).at(1), 'nakato@example.com');
    await tester.enterText(find.byType(TextFormField).at(3), 'secret123');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.textContaining('accept the terms'), findsOneWidget);
  });

  testWidgets('register rejects a weak password locally', (tester) async {
    await pumpScreen(tester, const RegisterScreen());
    await tester.enterText(find.byType(TextFormField).at(3), 'short');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.text('Use at least 8 characters'), findsOneWidget);
  });
}
