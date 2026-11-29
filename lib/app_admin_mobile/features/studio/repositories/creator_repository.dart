import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oenigma/core/utils/identity_validators.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

final creatorRepositoryProvider = Provider<CreatorRepository>((ref) {
  return CreatorRepository();
});

/// Repositório dedicado às operações mobile-first do Studio Creator
/// (Eventos, Fases, Enigmas, Dicas e isolamento por criador).
class CreatorRepository {
  Future<ParseUser?> getCurrentUser() async {
    return await ParseUser.currentUser() as ParseUser?;
  }

  bool isMasterAdmin(ParseUser? user) {
    if (user == null) return false;
    final role = (user.get<String>('role') ?? '').toLowerCase();
    final isAdmin = user.get<bool>('isAdmin') ?? false;
    return isAdmin || role == 'admin' || role == 'administrador';
  }

  /// Lista eventos do criador logado (ou todos quando administrador).
  Future<List<ParseObject>> fetchEvents() async {
    final user = await getCurrentUser();
    final isMaster = isMasterAdmin(user);

    QueryBuilder<ParseObject> query = QueryBuilder<ParseObject>(
      ParseObject('Event'),
    )..orderByDescending('createdAt');

    if (!isMaster && user?.objectId != null) {
      final creatorId = user!.objectId!;
      final qCreator = QueryBuilder<ParseObject>(ParseObject('Event'))
        ..whereEqualTo('creatorId', creatorId);
      final qOwner = QueryBuilder<ParseObject>(ParseObject('Event'))
        ..whereEqualTo('ownerId', creatorId);
      query = QueryBuilder.or(ParseObject('Event'), [qCreator, qOwner])
        ..orderByDescending('createdAt');
    }

    final response = await query.query();
    if (response.success && response.results != null) {
      return List<ParseObject>.from(response.results!);
    }
    if (!response.success && response.error != null) {
      throw Exception(response.error!.message);
    }
    return [];
  }

  /// Retorna o `@instagram` salvo do criador (sincronizando do servidor ou último evento).
  Future<String> fetchPreferredCreatorInstagram() async {
    final initialUser = await getCurrentUser();
    if (initialUser == null) return '';
    ParseUser user = initialUser;

    final cachedIg = IdentityValidators.normalizeInstagramHandle(
      user.get<String>('creatorInstagram') ?? user.get<String>('instagram'),
    );
    if (cachedIg.isNotEmpty) return cachedIg;

    if (user.sessionToken != null && user.sessionToken!.isNotEmpty) {
      try {
        final serverResp = await ParseUser.getCurrentUserFromServer(
          user.sessionToken!,
        );
        if ((serverResp?.success ?? false) && serverResp?.result is ParseUser) {
          user = serverResp!.result as ParseUser;
          final serverIg = IdentityValidators.normalizeInstagramHandle(
            user.get<String>('creatorInstagram') ?? user.get<String>('instagram'),
          );
          if (serverIg.isNotEmpty) return serverIg;
        }
      } catch (_) {}
    }

    if (user.objectId != null) {
      try {
        final events = await fetchEvents();
        for (final ev in events) {
          final evIg = IdentityValidators.normalizeInstagramHandle(
            ev.get<String>('creatorInstagram') ?? ev.get<String>('instagram'),
          );
          if (evIg.isNotEmpty) {
            user.set<String>('creatorInstagram', evIg);
            await user.pin();
            return evIg;
          }
        }
      } catch (_) {}
    }

    return '';
  }

  Future<String> saveEvent({
    String? eventId,
    required Map<String, dynamic> data,
  }) async {
    final user = await getCurrentUser();
    final payloadData = Map<String, dynamic>.from(data);

    final rawPayloadIg = payloadData['creatorInstagram']?.toString();
    final normPayloadIg = IdentityValidators.normalizeInstagramHandle(rawPayloadIg);
    if (normPayloadIg.isNotEmpty) {
      payloadData['creatorInstagram'] = normPayloadIg;
    } else {
      payloadData.remove('creatorInstagram');
    }

    if (eventId == null && user?.objectId != null) {
      payloadData.putIfAbsent('creatorId', () => user!.objectId);
      payloadData.putIfAbsent('ownerId', () => user!.objectId);
      payloadData.putIfAbsent(
        'creatorName',
        () => user!.get<String>('name') ?? user.username ?? 'Criador',
      );
      final userIg = IdentityValidators.normalizeInstagramHandle(
        user!.get<String>('creatorInstagram') ?? user.get<String>('instagram'),
      );
      if (userIg.isNotEmpty) {
        payloadData.putIfAbsent('creatorInstagram', () => userIg);
      }
    }

    final params = <String, dynamic>{
      'eventId': ?eventId,
      'data': payloadData,
    };

    final response = await ParseCloudFunction(
      'createOrUpdateEvent',
    ).execute(parameters: params);

    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao salvar evento.');
    }

    final savedIg = (response.result is Map &&
            response.result['creatorInstagram'] != null)
        ? response.result['creatorInstagram'].toString()
        : (payloadData['creatorInstagram']?.toString() ?? '');
    if (user != null && savedIg.isNotEmpty) {
      user.set<String>('creatorInstagram', savedIg);
      try {
        await user.pin();
      } catch (_) {}
    }

    if (response.result is Map && response.result['eventId'] != null) {
      return response.result['eventId'].toString();
    }
    return eventId ?? '';
  }

  Future<void> toggleEventStatus(String eventId, String newStatus) async {
    final response = await ParseCloudFunction('toggleEventStatus').execute(
      parameters: {'eventId': eventId, 'newStatus': newStatus},
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao alterar status.');
    }
  }

  Future<void> deleteEvent(String eventId) async {
    final response = await ParseCloudFunction(
      'deleteEvent',
    ).execute(parameters: {'eventId': eventId});
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao excluir evento.');
    }
  }

  // --- FASES ---

  Future<List<ParseObject>> fetchPhases(String eventId) async {
    final qPointer = QueryBuilder<ParseObject>(ParseObject('Phase'))
      ..whereEqualTo(
        'event',
        (ParseObject('Event')..objectId = eventId).toPointer(),
      );
    final qId = QueryBuilder<ParseObject>(ParseObject('Phase'))
      ..whereEqualTo('eventId', eventId);

    final query = QueryBuilder.or(ParseObject('Phase'), [qPointer, qId])
      ..orderByAscending('order');

    final response = await query.query();
    if (response.success && response.results != null) {
      return List<ParseObject>.from(response.results!);
    }
    return [];
  }

  Future<String> savePhase({
    required String eventId,
    String? phaseId,
    required Map<String, dynamic> data,
  }) async {
    final response = await ParseCloudFunction('createOrUpdatePhase').execute(
      parameters: {
        'eventId': eventId,
        'phaseId': ?phaseId,
        'data': data,
      },
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao salvar fase.');
    }
    if (response.result is Map && response.result['phaseId'] != null) {
      return response.result['phaseId'].toString();
    }
    return phaseId ?? '';
  }

  Future<void> deletePhase({
    required String eventId,
    required String phaseId,
  }) async {
    final response = await ParseCloudFunction('deletePhase').execute(
      parameters: {'eventId': eventId, 'phaseId': phaseId},
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao excluir fase.');
    }
  }

  // --- ENIGMAS ---

  Future<List<ParseObject>> fetchEnigmas({
    required String eventId,
    String? phaseId,
  }) async {
    final QueryBuilder<ParseObject> query;
    if (phaseId != null && phaseId.isNotEmpty) {
      final qPtr = QueryBuilder<ParseObject>(ParseObject('Enigma'))
        ..whereEqualTo(
          'phase',
          (ParseObject('Phase')..objectId = phaseId).toPointer(),
        );
      final qId = QueryBuilder<ParseObject>(ParseObject('Enigma'))
        ..whereEqualTo('phaseId', phaseId);
      query = QueryBuilder.or(ParseObject('Enigma'), [qPtr, qId]);
    } else {
      final qPtr = QueryBuilder<ParseObject>(ParseObject('Enigma'))
        ..whereEqualTo(
          'event',
          (ParseObject('Event')..objectId = eventId).toPointer(),
        );
      final qId = QueryBuilder<ParseObject>(ParseObject('Enigma'))
        ..whereEqualTo('eventId', eventId);
      query = QueryBuilder.or(ParseObject('Enigma'), [qPtr, qId]);
    }

    query.orderByAscending('order');
    final response = await query.query();
    if (response.success && response.results != null) {
      return List<ParseObject>.from(response.results!);
    }
    return [];
  }

  Future<String> saveEnigma({
    required String eventId,
    String? phaseId,
    String? enigmaId,
    required Map<String, dynamic> data,
  }) async {
    final response = await ParseCloudFunction('createOrUpdateEnigma').execute(
      parameters: {
        'eventId': eventId,
        'phaseId': ?phaseId,
        'enigmaId': ?enigmaId,
        'data': data,
      },
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao salvar enigma.');
    }
    if (response.result is Map && response.result['enigmaId'] != null) {
      return response.result['enigmaId'].toString();
    }
    return enigmaId ?? '';
  }

  Future<void> deleteEnigma(String enigmaId) async {
    final response = await ParseCloudFunction('deleteEnigma').execute(
      parameters: {'enigmaId': enigmaId},
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao excluir enigma.');
    }
  }

  // --- DICAS (HINTS) ---

  Future<List<ParseObject>> fetchHints({String? linkedEnigmaId}) async {
    final user = await getCurrentUser();
    final isMaster = isMasterAdmin(user);

    final query = QueryBuilder<ParseObject>(ParseObject('Hint'))
      ..orderByDescending('createdAt');

    if (linkedEnigmaId != null && linkedEnigmaId.isNotEmpty) {
      query
        ..whereEqualTo('linkedEnigmaId', linkedEnigmaId)
        ..orderByAscending('order');
    } else if (!isMaster && user?.objectId != null) {
      query.whereEqualTo('creatorId', user!.objectId);
    }

    final response = await query.query();
    if (response.success && response.results != null) {
      return List<ParseObject>.from(response.results!);
    }
    return [];
  }

  Future<String> saveHint({
    String? hintId,
    required Map<String, dynamic> data,
  }) async {
    final user = await getCurrentUser();
    final payloadData = Map<String, dynamic>.from(data);
    if (hintId == null && user?.objectId != null) {
      payloadData.putIfAbsent('creatorId', () => user!.objectId);
    }

    final response = await ParseCloudFunction('createOrUpdateHint').execute(
      parameters: {
        'hintId': ?hintId,
        'data': payloadData,
      },
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao salvar dica.');
    }
    if (response.result is Map && response.result['hintId'] != null) {
      return response.result['hintId'].toString();
    }
    return hintId ?? '';
  }

  Future<void> assignHintToEnigma({
    required String hintId,
    String? enigmaId,
    String? eventId,
    String? eventName,
  }) async {
    final response = await ParseCloudFunction('assignHintToEnigma').execute(
      parameters: {
        'hintId': hintId,
        'enigmaId': ?enigmaId,
        'eventId': ?eventId,
        'eventName': ?eventName,
      },
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao vincular dica.');
    }
  }

  Future<void> deleteHint(String hintId) async {
    final response = await ParseCloudFunction('deleteHint').execute(
      parameters: {'hintId': hintId},
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao excluir dica.');
    }
  }

  /// Métricas resumidas do criador para exibição no cabeçalho / perfil.
  Future<Map<String, int>> fetchStudioMetrics() async {
    final events = await fetchEvents();
    final openEvents = events.where((e) => e.get<String>('status') == 'open').length;
    final draftEvents = events.where((e) => e.get<String>('status') != 'open').length;

    int enigmasCount = 0;
    final eventIds = events.map((e) => e.objectId).whereType<String>().toList();
    if (eventIds.isNotEmpty) {
      final eq = QueryBuilder<ParseObject>(ParseObject('Enigma'))
        ..whereContainedIn('eventId', eventIds);
      final countRes = await eq.count();
      if (countRes.success) {
        enigmasCount = countRes.count;
      }
    }

    return {
      'totalEvents': events.length,
      'openEvents': openEvents,
      'draftEvents': draftEvents,
      'totalEnigmas': enigmasCount,
    };
  }

  /// Clona uma expedição completa (Evento + Fases + Enigmas + Dicas) como rascunho.
  Future<String> duplicateEvent(String eventId, {String? newTitle}) async {
    final response = await ParseCloudFunction('duplicateEvent').execute(
      parameters: {
        'eventId': eventId,
        'newTitle': ?newTitle,
      },
    );
    if (!response.success) {
      throw Exception(response.error?.message ?? 'Erro ao duplicar evento.');
    }
    if (response.result is Map && response.result['eventId'] != null) {
      return response.result['eventId'].toString();
    }
    return '';
  }

  /// Busca funil de conversão, engajamento por enigma e faturamento estimado do evento.
  Future<Map<String, dynamic>> fetchEventAnalytics(String eventId) async {
    final response = await ParseCloudFunction('getCreatorEventAnalytics').execute(
      parameters: {'eventId': eventId},
    );
    if (!response.success || response.result is! Map) {
      throw Exception(
        response.error?.message ?? 'Erro ao carregar analytics do evento.',
      );
    }
    return Map<String, dynamic>.from(response.result as Map);
  }

  /// Busca resumo multi-tenant, taxa de comissão e estimativa de receita do criador.
  Future<Map<String, dynamic>> fetchCreatorProfileSummary() async {
    final response = await ParseCloudFunction('getCreatorProfileSummary').execute();
    if (!response.success || response.result is! Map) {
      throw Exception(
        response.error?.message ?? 'Erro ao carregar resumo do tenant.',
      );
    }
    return Map<String, dynamic>.from(response.result as Map);
  }

  /// Reenvia uma expedição editada para revisão da equipe de moderação.
  Future<void> resubmitEventForReview(String eventId, {String? notes}) async {
    final response = await ParseCloudFunction('resubmitEventForReview').execute(
      parameters: {
        'eventId': eventId,
        'notes': ?notes,
      },
    );
    if (!response.success) {
      throw Exception(
        response.error?.message ?? 'Erro ao reenviar para moderação.',
      );
    }
  }

  /// Gera rascunho completo de expedição (evento, fases, enigmas e dicas) via IA Gemini no servidor.
  Future<Map<String, dynamic>> generateEventBlueprint({
    required String theme,
    required String location,
    required String eventType,
    required int phasesCount,
    required int enigmasCount,
    required String difficulty,
    required String prize,
    required double ticketPrice,
    required String narrativeTone,
    required List<String> enigmaStyles,
    required bool enableTools,
  }) async {
    final response = await ParseCloudFunction('generateEventBlueprint').execute(
      parameters: {
        'theme': theme,
        'location': location,
        'eventType': eventType,
        'phasesCount': phasesCount,
        'enigmasCount': enigmasCount,
        'difficulty': difficulty,
        'prize': prize,
        'ticketPrice': ticketPrice,
        'narrativeTone': narrativeTone,
        'enigmaStyles': enigmaStyles,
        'enableTools': enableTools,
      },
    );
    if (!response.success ||
        response.result is! Map ||
        response.result['blueprint'] is! Map) {
      throw Exception(
        response.error?.message ?? 'Erro ao gerar roteiro com IA.',
      );
    }
    return Map<String, dynamic>.from(response.result['blueprint'] as Map);
  }

  /// Copiloto de IA para gerar um enigma novo, melhorar enunciado ou sugerir 3 dicas.
  Future<Map<String, dynamic>> generateEnigmaCopilot({
    required String mode,
    required String eventName,
    required String eventLocation,
    required String eventType,
    String? phaseTitle,
    String? prompt,
    String? existingTitle,
    String? existingInstruction,
    String? existingCode,
    String difficulty = 'MÉDIA',
    String preferredType = 'text',
  }) async {
    final response = await ParseCloudFunction('generateEnigmaCopilot').execute(
      parameters: {
        'mode': mode,
        'eventName': eventName,
        'eventLocation': eventLocation,
        'eventType': eventType,
        'phaseTitle': ?phaseTitle,
        'prompt': ?prompt,
        'existingTitle': ?existingTitle,
        'existingInstruction': ?existingInstruction,
        'existingCode': ?existingCode,
        'difficulty': difficulty,
        'preferredType': preferredType,
      },
    );
    if (!response.success ||
        response.result is! Map ||
        response.result['suggestion'] is! Map) {
      throw Exception(
        response.error?.message ?? 'Erro ao consultar Copiloto IA.',
      );
    }
    return Map<String, dynamic>.from(response.result['suggestion'] as Map);
  }

  /// Persiste atomicamente o rascunho revisado (Evento, Fases, Enigmas e Dicas) como rascunho.
  Future<String> commitAiEventBlueprint(Map<String, dynamic> blueprint) async {
    final response = await ParseCloudFunction('commitAiEventBlueprint').execute(
      parameters: {'blueprint': blueprint},
    );
    if (!response.success || response.result is! Map) {
      throw Exception(
        response.error?.message ?? 'Erro ao salvar expedição gerada pela IA.',
      );
    }
    return response.result['eventId']?.toString() ?? '';
  }
}
