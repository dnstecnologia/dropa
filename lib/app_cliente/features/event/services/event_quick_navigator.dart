import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

import 'package:oenigma/app_cliente/features/enigma/screens/enigma_screen.dart';
import 'package:oenigma/app_cliente/features/event/providers/event_repository_provider.dart';
import 'package:oenigma/app_cliente/features/event/screens/event_details_screen.dart';
import 'package:oenigma/app_cliente/features/event/screens/event_progress_screen.dart';
import 'package:oenigma/app_cliente/features/event/screens/lobby_find_and_win_screen.dart';
import 'package:oenigma/core/models/enigma_model.dart';
import 'package:oenigma/core/models/event_model.dart';
import 'package:oenigma/core/models/phase_model.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Roteamento expresso de eventos: elimina telas intermediárias redundantes
/// para jogadores já inscritos ou eventos rápidos gratuitos (Ache & Ganhe).
class EventQuickNavigator {
  static bool isSubscribed(EventModel event, Map<String, dynamic> playerData) {
    final events = playerData['events'];
    if (events is Map) {
      return events[event.id] != null;
    }
    return false;
  }

  static bool isLoggedIn(Map<String, dynamic> playerData) {
    final name = playerData['name']?.toString().trim() ?? '';
    return playerData.isNotEmpty && name.isNotEmpty;
  }

  static Future<void> openFromHome(
    BuildContext context,
    WidgetRef ref, {
    required EventModel event,
    required Map<String, dynamic> playerData,
    bool forceDetails = false,
    VoidCallback? onReturn,
  }) async {
    if (forceDetails) {
      await _openDetails(
        context,
        event: event,
        playerData: playerData,
        onReturn: onReturn,
      );
      return;
    }

    final bool subscribed = isSubscribed(event, playerData);
    final bool loggedIn = isLoggedIn(playerData);

    // 1. Já inscrito -> pula EventDetailsScreen e cai direto no jogo
    if (subscribed) {
      if (event.eventType == 'find_and_win') {
        await openFindAndWinDirect(
          context,
          ref,
          event: event,
          playerData: playerData,
          onReturn: onReturn,
        );
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EventProgressScreen(event: event),
          ),
        );
        onReturn?.call();
      }
      return;
    }

    // 2. Drop gratuito Ache & Ganhe para usuário logado -> inscrição em 1 toque e abre direto o enigma
    if (loggedIn &&
        event.price <= 0 &&
        event.eventType == 'find_and_win' &&
        event.status == 'open') {
      try {
        await ref.read(eventRepositoryProvider).subscribeToEvent(event.id);
        final eventsMap = playerData['events'];
        if (eventsMap is Map) {
          eventsMap[event.id] = {
            'currentPhase': 1,
            'currentEnigma': 1,
            'hintsPurchased': [],
          };
        }
        SoundService.playSuccess();
        HapticFeedback.mediumImpact();
        if (!context.mounted) return;
        await openFindAndWinDirect(
          context,
          ref,
          event: event,
          playerData: playerData,
          onReturn: onReturn,
        );
        return;
      } on ParseError catch (e) {
        if (!context.mounted) return;
        SoundService.playError();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      } catch (_) {
        if (!context.mounted) return;
      }
    }

    // 3. Visitante ou evento pago ainda não inscrito -> detalhes completos para conversão segura
    if (!context.mounted) return;
    await _openDetails(
      context,
      event: event,
      playerData: playerData,
      onReturn: onReturn,
    );
  }

  /// Carrega imediatamente os baús de um evento Ache & Ganhe e abre direto o primeiro livre
  /// na EnigmaScreen (Opção B), com Lobby compacto como fallback se tudo já estiver encerrado.
  static Future<void> openFindAndWinDirect(
    BuildContext context,
    WidgetRef ref, {
    required EventModel event,
    Map<String, dynamic>? playerData,
    List<EnigmaModel>? prefetchedEnigmas,
    VoidCallback? onReturn,
  }) async {
    try {
      final enigmas =
          prefetchedEnigmas ??
          await ref.read(eventRepositoryProvider).getSafeEventEnigmas(event.id);

      if (!context.mounted) return;

      final openSorted = enigmas.where((e) => e.status != 'closed').toList()
        ..sort((a, b) {
          final da = a.approxDistanceMeters;
          final db = b.approxDistanceMeters;
          if (da != null && db != null && da != db) return da.compareTo(db);
          if (da != null && db == null) return -1;
          if (da == null && db != null) return 1;
          return a.order.compareTo(b.order);
        });
      final firstOpen = openSorted.firstOrNull;

      if (enigmas.isNotEmpty && firstOpen != null) {
        final phase = PhaseModel(
          id: 'find_and_win',
          order: 1,
          enigmas: enigmas,
        );

        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EnigmaScreen(
              event: event,
              phase: phase,
              initialEnigma: firstOpen,
              findAndWinEnigmas: enigmas,
              playerData: playerData,
              onEnigmaSolved: () => onReturn?.call(),
            ),
          ),
        );
        onReturn?.call();
        return;
      }

      // Todos os baús encerrados ou lista vazia -> Lobby enxuto de encerramento
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LobbyFindEndWinScreen(
            event: event,
            initialEnigmas: enigmas,
            playerData: playerData,
          ),
        ),
      );
      onReturn?.call();
    } catch (_) {
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LobbyFindEndWinScreen(
            event: event,
            playerData: playerData,
          ),
        ),
      );
      onReturn?.call();
    }
  }

  static Future<void> _openDetails(
    BuildContext context, {
    required EventModel event,
    required Map<String, dynamic> playerData,
    VoidCallback? onReturn,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventDetailsScreen(
          event: event,
          playerData: playerData,
        ),
      ),
    );
    onReturn?.call();
  }
}
