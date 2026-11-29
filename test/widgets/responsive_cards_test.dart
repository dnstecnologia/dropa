import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oenigma/app_cliente/features/enigma/widgets/tactical_tools_onboarding_banner.dart';
import 'package:oenigma/app_cliente/features/event/widgets/event_card.dart';
import 'package:oenigma/app_cliente/features/home/widgets/home_banner_carousel.dart';
import 'package:oenigma/core/models/banner_model.dart';
import 'package:oenigma/core/models/event_model.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  EventModel sampleEvent({
    String id = 'ev_test_1',
    bool isFree = true,
    String prizeType = 'dinheiro',
    String? prizeImageUrl,
  }) {
    return EventModel(
      id: id,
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
      prizeType: prizeType,
      prizeImageUrl: prizeImageUrl,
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

  testWidgets('Grid EventCard omits event image even when prizeType is objeto with image URL',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 170,
              height: 170,
              child: EventCard(
                event: sampleEvent(
                  prizeType: 'objeto',
                  prizeImageUrl: 'https://example.com/prize.png',
                ),
                playerData: const {'name': 'Caçador'},
                onReturn: () {},
                isGridCompact: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CachedNetworkImage), findsNothing);
  });

  testWidgets('Showcase EventCard displays event image when prizeType is objeto with image URL',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 340,
              height: 250,
              child: EventCard(
                event: sampleEvent(
                  prizeType: 'objeto',
                  prizeImageUrl: 'https://example.com/prize.png',
                ),
                playerData: const {'name': 'Caçador'},
                onReturn: () {},
                isGridCompact: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CachedNetworkImage), findsOneWidget);
  });

  testWidgets('First 4 grid cards remain visible inside 360x640 viewport even with taller banner',
      (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    const double viewportHeight = 640.0;
    final double bannerHeight = (viewportHeight * 0.215).clamp(124.0, 152.0);
    final events = List.generate(
      6,
      (i) => sampleEvent(id: 'ev_grid_$i'),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: viewportHeight,
              child: Column(
                children: [
                  const SizedBox(height: 62), // Header
                  SizedBox(height: bannerHeight + 4), // Banner aumentado
                  const SizedBox(height: 37), // Section header
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, area) {
                        const double verticalGridPad = 8.0;
                        const double rowSpacing = 8.0;
                        final double rowHeight =
                            ((area.maxHeight - verticalGridPad - rowSpacing) / 2)
                                .clamp(112.0, 210.0);
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                          itemCount: events.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: rowSpacing,
                            mainAxisExtent: rowHeight,
                          ),
                          itemBuilder: (context, index) => EventCard(
                            key: ValueKey('grid_card_$index'),
                            event: events[index],
                            playerData: const {'name': 'Caçador'},
                            onReturn: () {},
                            isGridCompact: true,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(errors, isEmpty);
    for (int i = 0; i < 4; i++) {
      final cardFinder = find.byKey(ValueKey('grid_card_$i'));
      expect(cardFinder, findsOneWidget);
      final bottom = tester.getBottomRight(cardFinder).dy;
      expect(bottom, lessThanOrEqualTo(viewportHeight));
    }
  });

  testWidgets('HomeBannerCarousel places CTA button below description and clear of background icon without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const banner = BannerModel(
      id: 'b1',
      title: 'Prêmio R\$ 2.000,00 no Centro',
      description: 'Resolva o enigma final e garanta o prêmio na hora.',
      buttonText: 'PARTICIPAR AGORA',
      bgIcon: 'trophy',
      tagText: 'DESTAQUE',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: HomeBannerCarousel(
              isCompact: true,
              compactHeight: 124.0,
              initialBanners: [banner],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final descFinder = find.text('Resolva o enigma final e garanta o prêmio na hora.');
    final ctaFinder = find.text('PARTICIPAR AGORA');
    expect(descFinder, findsOneWidget);
    expect(ctaFinder, findsOneWidget);

    final descRect = tester.getRect(descFinder);
    final ctaRect = tester.getRect(ctaFinder);
    expect(ctaRect.top, greaterThanOrEqualTo(descRect.bottom));
    expect(ctaRect.right, lessThan(290.0));
  });
}
