import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oenigma/app_cliente/features/enigma/widgets/tactical_tools_onboarding_banner.dart';
import 'package:oenigma/app_cliente/features/event/widgets/event_card.dart';
import 'package:oenigma/core/models/event_model.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  EventModel sampleEvent({bool isFree = true, bool isSubscribed = false}) {
    return EventModel(
      id: 'ev_test_1',
      name: 'Caçada Relâmpago Muito Longa Para Testar Overflow Horizontal',
      prize: 'R\$ 1.500,00',
      price: isFree ? 0.0 : 19.90,
      icon: 'trophy',
      startDate: '2026-11-28T12:00:00Z',
      location: 'Canaã dos Carajás - Centro Histórico',
      fullDescription: 'Descrição de teste',
      status: 'open',
      playerCount: 42,
      eventType: 'find_and_win',
      prizeType: 'dinheiro',
      difficulty: 'MÉDIA',
      creatorName: 'Criador Teste',
      creatorInstagram: '@criador_super_extenso_teste',
    );
  }

  testWidgets('EventCard grid tile renders cleanly at tight 150x124 without overflow',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 150,
                height: 124,
                child: EventCard(
                  event: sampleEvent(isFree: false),
                  playerData: const {
                    'name': 'Explorador',
                    'events': {'ev_test_1': {'currentPhase': 1}},
                  },
                  onReturn: () {},
                  isGridCompact: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(errors, isEmpty);
    expect(find.text('CONTINUAR'), findsOneWidget);
  });

  testWidgets('EventCard full showcase renders cleanly at 320px narrow screen without overflow',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 240,
                child: EventCard(
                  event: sampleEvent(isFree: true),
                  playerData: const {'name': 'Caçador'},
                  onReturn: () {},
                  isGridCompact: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(errors, isEmpty);
    expect(find.text('CAÇAR AGORA'), findsOneWidget);
  });

  testWidgets('TacticalToolsOnboardingBanner shows once and persists dismissal',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TacticalToolsOnboardingBanner(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('COMO FUNCIONAM OS SENSORES'), findsOneWidget);
    await tester.tap(find.text('ENTENDI'));
    await tester.pumpAndSettle();

    expect(find.text('COMO FUNCIONAM OS SENSORES'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('seen_tactical_tools_onboarding_v1'), isTrue);
  });
}
