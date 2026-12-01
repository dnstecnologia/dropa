import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:oenigma/app_cliente/features/auth/screens/login_screen.dart';
import 'package:oenigma/app_cliente/features/auth/screens/signup_screen.dart';
import 'package:oenigma/app_cliente/features/home/providers/deep_link_provider.dart';
import 'package:oenigma/app_cliente/features/wallet/widgets/wallet_withdraw_sheet.dart';
import 'package:oenigma/core/utils/app_links.dart';
import 'package:oenigma/core/utils/identity_validators.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('IdentityValidators validates CPF digits, calendar dates, and masking', () {
    expect(IdentityValidators.isValidCpf('529.982.247-25'), isTrue);
    expect(IdentityValidators.isValidCpf('111.111.111-11'), isFalse);
    expect(IdentityValidators.isValidCpf('52998224726'), isFalse);
    expect(IdentityValidators.formatCpf('52998224725'), '529.982.247-25');
    expect(IdentityValidators.formatMaskedCpf('52998224725'), '529.***.***-25');

    expect(IdentityValidators.normalizeBirthDate('5/3/1995'), '05/03/1995');
    expect(IdentityValidators.normalizeBirthDate('1995-03-05'), '05/03/1995');
    expect(IdentityValidators.normalizeBirthDate('29/02/2001'), isEmpty);
    expect(IdentityValidators.validateBirthDateField('31/04/1999'), isNotNull);
  });

  testWidgets('Player LoginScreen uses CPF and BirthDate without PIN/password and renders cleanly at 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('CPF CADASTRADO'), findsOneWidget);
    expect(find.text('DATA DE NASCIMENTO'), findsOneWidget);
    expect(find.text('ENTRAR NA CAÇADA'), findsOneWidget);
    expect(find.textContaining('SENHA'), findsNothing);
  });

  testWidgets('Player SignUpScreen enforces immutable CPF and BirthDate without overflow at 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: SignUpScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('IDENTIDADE IMUTÁVEL'), findsOneWidget);
    expect(find.text('ATIVAR CONTA'), findsOneWidget);
  });

  testWidgets('WalletWithdrawSheet locks Pix withdrawal to registered account CPF only',
      (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WalletWithdrawSheet(
            currentBalance: 150.0,
            userCpf: '52998224725',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('CHAVE PIX VINCULADA (CPF)'), findsOneWidget);
    expect(find.text('529.982.247-25'), findsOneWidget);
    expect(find.text('CNPJ'), findsNothing);
    expect(find.text('Chave Aleatória'), findsNothing);
    expect(find.text('SOLICITAR SAQUE PIX CPF'), findsOneWidget);
  });

  test('AppLinks, DeepLink extraction and IdentityValidators handle promo links, referrals and Instagram', () {
    final studioUri = Uri.parse('https://dropa.darlan-mab.workers.dev/studio/');
    expect(
      AppLinks.playerEventInviteUrl('ev123', currentBase: studioUri, isWeb: true),
      'https://dropa.darlan-mab.workers.dev/?eventId=ev123',
    );
    expect(
      AppLinks.playerEventInviteUrl('ev123', isWeb: false),
      'https://dropa.darlan-mab.workers.dev/?eventId=ev123',
    );
    expect(
      AppLinks.playerReferralUrl('ENIGMA-ABC123', currentBase: studioUri, isWeb: true),
      'https://dropa.darlan-mab.workers.dev/?ref=ENIGMA-ABC123',
    );

    final ghStudioUri = Uri.parse('https://dnstecnologia.github.io/oenigma/studio/');
    expect(
      AppLinks.playerEventInviteUrl('ev123', currentBase: ghStudioUri, isWeb: true),
      'https://dnstecnologia.github.io/oenigma/?eventId=ev123',
    );

    expect(
      extractDeepLinkEventId(Uri.parse('https://dnstecnologia.github.io/oenigma/?eventId=ev999')),
      'ev999',
    );
    expect(
      extractDeepLinkReferralCode(Uri.parse('https://dnstecnologia.github.io/oenigma/?ref=abc123')),
      'ENIGMA-ABC123',
    );
    expect(
      extractDeepLinkReferralCode(Uri.parse('https://dnstecnologia.github.io/oenigma/#/r/xyz987')),
      'ENIGMA-XYZ987',
    );

    expect(
      IdentityValidators.normalizeInstagramHandle('https://instagram.com/o.enigma_app/'),
      '@o.enigma_app',
    );
    expect(IdentityValidators.validateInstagramField(''), isNotNull);
    expect(IdentityValidators.validateInstagramField('@o.enigma'), isNull);
  });
}
