import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oenigma/app_cliente/features/certificate/screens/winner_certificate_screen.dart';
import 'package:oenigma/app_cliente/features/enigma/repositories/enigma_repository.dart';
import 'package:oenigma/app_cliente/features/enigma/services/decoy_location_service.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/enigma_dialogs.dart';
import 'package:oenigma/app_cliente/features/event/repositories/event_repository.dart';
import 'package:oenigma/core/models/enigma_model.dart';
import 'package:oenigma/core/models/event_model.dart';
import 'package:oenigma/core/models/phase_model.dart';
import 'package:oenigma/core/services/haptic_proximity_service.dart';
import 'package:oenigma/core/services/location_shield_service.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/dialogs/completion_dialog.dart';
import 'package:oenigma/core/widgets/dialogs/cooldown_dialog.dart';

/// Controller para gerenciar todo o ciclo de vida, estado, telemetria GPS e
/// requisições da tela do Enigma.
class EnigmaController extends ChangeNotifier {
  final EventModel event;
  final PhaseModel phase;
  final EnigmaRepository _enigmaRepository;
  final EventRepository _eventService;

  late EnigmaModel _currentEnigma;
  bool _isLoading = false;
  bool _isLoadingHints = true;
  StreamSubscription<Position>? _locationSubscription;
  bool _isNear = false;
  double? _distance;
  bool _hasGpsPermission = true;
  String? _gpsStatusMessage;
  double? _gpsAccuracy;
  double? _lastKnownLat;
  double? _lastKnownLng;
  bool _isOfflineMode = false;
  int _wrongAttempts = 0;
  bool _isBlocked = false;
  Timer? _statusPollTimer;
  Timer? _findAndWinRefreshTimer;
  bool _disposed = false;
  List<EnigmaModel> _findAndWinEnigmas = [];

  // Ferramentas e Dicas (Padrão: 15 minutos = 900s de uso ativo)
  bool _hasAr = false;
  bool _hasMap = false;
  bool _hasRadar = false;
  bool? _arEnabledFromServer;
  bool? _radarEnabledFromServer;
  bool? _mapEnabledFromServer;
  int _selectedTacticalTab = 0;
  Map<String, double>? _destinationLocation;
  double _arPrice = 15.0;
  double _radarPrice = 2.99;
  double _mapPrice = 4.99;
  int _arRemainingSeconds = 900;
  int _radarRemainingSeconds = 900;
  int _mapRemainingSeconds = 900;

  // Gerenciamento seguro de tempo de uso ativo (Zero Trust)
  String? _activeTool;
  Timer? _activeToolTimer;
  int _unsyncedSeconds = 0;

  List<ParseObject> _hintsList = [];
  List<String> _hintsPurchased = [];

  EnigmaController({
    required this.event,
    required this.phase,
    required EnigmaModel initialEnigma,
    List<EnigmaModel> findAndWinEnigmas = const [],
    EnigmaRepository? enigmaRepository,
    EventRepository? eventService,
  })  : _currentEnigma = initialEnigma,
        _findAndWinEnigmas = List<EnigmaModel>.from(findAndWinEnigmas),
        _enigmaRepository = enigmaRepository ?? EnigmaRepository(),
        _eventService = eventService ?? EventRepository() {
    if (!isClassic && _findAndWinEnigmas.isEmpty) {
      _findAndWinEnigmas = [initialEnigma];
    }
    if (!isClassic) {
      _startFindAndWinPolling();
    }
  }

  // Getters de Estado
  EnigmaModel get currentEnigma => _currentEnigma;
  bool get isLoading => _isLoading;
  bool get isLoadingHints => _isLoadingHints;
  bool get isNear => _isNear;
  double? get distance => _distance;
  bool get hasGpsPermission => _hasGpsPermission;
  String? get gpsStatusMessage => _gpsStatusMessage;
  double? get gpsAccuracy => _gpsAccuracy;
  bool get isOfflineMode => _isOfflineMode;
  int get wrongAttempts => _wrongAttempts;
  bool get isBlocked => _isBlocked;
  bool get hasAr => _hasAr;
  bool get hasMap => _hasMap;
  bool get hasRadar => _hasRadar;
  bool get arEnabled => _arEnabledFromServer ?? _currentEnigma.hasAr;
  bool get radarEnabled => _radarEnabledFromServer ?? _currentEnigma.hasRadar;
  bool get mapEnabled => _mapEnabledFromServer ?? _currentEnigma.hasMap;
  bool get hasAnyCreatorEnabledTool => arEnabled || radarEnabled || mapEnabled;
  int get selectedTacticalTab => _selectedTacticalTab;
  Map<String, double>? get destinationLocation => _destinationLocation;
  double get arPrice => _arPrice;
  double get radarPrice => _radarPrice;
  double get mapPrice => _mapPrice;
  int get arRemainingSeconds => _arRemainingSeconds;
  int get radarRemainingSeconds => _radarRemainingSeconds;
  int get mapRemainingSeconds => _mapRemainingSeconds;
  String? get activeTool => _activeTool;

  List<String> get toolsPurchased {
    final list = <String>[];
    if (_hasAr && _arRemainingSeconds > 0) list.add('ar');
    if (_hasRadar && _radarRemainingSeconds > 0) list.add('radar');
    if (_hasMap && _mapRemainingSeconds > 0) list.add('map');
    return list;
  }

  Map<String, int> get toolTimes => {
    'ar': _arRemainingSeconds,
    'radar': _radarRemainingSeconds,
    'map': _mapRemainingSeconds,
  };
  List<ParseObject> get hintsList => _hintsList;
  List<String> get hintsPurchased => _hintsPurchased;

  bool get isClassic => event.eventType == 'classic';
  bool get isGpsEnigma => _currentEnigma.type == 'gps';
  bool get isActionReady => (!isGpsEnigma || _isNear) && !_isBlocked;
  bool get enableToolTimer => _currentEnigma.enableToolTimer;
  bool get enableFakeTargets => _currentEnigma.enableFakeTargets;

  List<EnigmaModel> get findAndWinEnigmas => _findAndWinEnigmas;

  List<EnigmaModel> get orderedFindAndWinEnigmas {
    final copy = List<EnigmaModel>.from(_findAndWinEnigmas);
    copy.sort((a, b) {
      final aClosed = a.status == 'closed' ? 1 : 0;
      final bClosed = b.status == 'closed' ? 1 : 0;
      if (aClosed != bClosed) return aClosed.compareTo(bClosed);

      final aDist = a.approxDistanceMeters;
      final bDist = b.approxDistanceMeters;
      if (aDist != null && bDist != null && aDist != bDist) {
        return aDist.compareTo(bDist);
      }
      if (aDist != null && bDist == null) return -1;
      if (aDist == null && bDist != null) return 1;

      return a.order.compareTo(b.order);
    });
    return copy;
  }

  bool get hasMultipleFindAndWinChests =>
      !isClassic && _findAndWinEnigmas.length > 1;
  int get availableFindAndWinCount =>
      _findAndWinEnigmas.where((e) => e.status != 'closed').length;
  int get totalFindAndWinCount => _findAndWinEnigmas.length;
  double get remainingFindAndWinPrize => _findAndWinEnigmas
      .where((e) => e.status != 'closed')
      .fold(0.0, (sum, e) => sum + e.prize);

  void _startFindAndWinPolling() {
    _findAndWinRefreshTimer?.cancel();
    refreshFindAndWinEnigmas();
    _findAndWinRefreshTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => refreshFindAndWinEnigmas(),
    );
  }

  Future<void> refreshFindAndWinEnigmas() async {
    if (_disposed || isClassic) return;
    try {
      final list = await _eventService.getSafeEventEnigmas(
        event.id,
        latitude: _lastKnownLat,
        longitude: _lastKnownLng,
      );
      if (_disposed || list.isEmpty) return;
      _findAndWinEnigmas = list;
      final updatedCurrent = list
          .where((e) => e.id == _currentEnigma.id)
          .firstOrNull;
      if (updatedCurrent != null) {
        _currentEnigma = updatedCurrent;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> switchEnigma(EnigmaModel target, BuildContext context) async {
    if (target.id == _currentEnigma.id) return;
    if (target.status == 'closed') {
      SoundService.playError();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Este baú já foi saqueado por outro caçador.'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return;
    }

    HapticFeedback.selectionClick();
    SoundService.playClick();
    _currentEnigma = target;
    _hintsList = [];
    _hintsPurchased = [];
    _wrongAttempts = 0;
    notifyListeners();
    await resetEnigmaState(context);
  }

  void _markCurrentChestClosed() {
    final now = DateTime.now();
    _currentEnigma = _currentEnigma.copyWith(status: 'closed', closedAt: now);
    _findAndWinEnigmas = _findAndWinEnigmas
        .map((e) => e.id == _currentEnigma.id ? _currentEnigma : e)
        .toList();
    notifyListeners();
  }

  double? get targetLatitude =>
      _destinationLocation?['latitude'] ?? _currentEnigma.location?.latitude;
  double? get targetLongitude =>
      _destinationLocation?['longitude'] ?? _currentEnigma.location?.longitude;

  /// Retorna deterministamente os alvos da caçada:
  /// Se enableFakeTargets for false, retorna APENAS o alvo real da relíquia!
  /// Se enableFakeTargets for true, retorna os 5 alvos (1 real + 4 fakes num raio de 300m).
  List<DecoyTarget> get targets {
    final lat = targetLatitude;
    final lng = targetLongitude;
    if (lat == null || lng == null) return [];
    if (!_currentEnigma.enableFakeTargets) {
      return [
        DecoyTarget(
          index: 1,
          label: 'Alvo Principal',
          latitude: lat,
          longitude: lng,
          isReal: true,
        ),
      ];
    }
    return DecoyLocationService.generateTargets(
      enigmaId: _currentEnigma.id,
      trueLatitude: lat,
      trueLongitude: lng,
    );
  }

  void setSelectedTacticalTab(int index) {
    _selectedTacticalTab = index;
    if (!_currentEnigma.enableToolTimer) {
      // Cronômetro desabilitado no painel admin para este enigma: uso livre
      setActiveTool(null);
      notifyListeners();
      return;
    }
    switch (index) {
      case 1:
        if (_hasAr && _arRemainingSeconds > 0) {
          setActiveTool('ar');
        } else {
          setActiveTool(null);
        }
        break;
      case 2:
        if (_hasRadar && _radarRemainingSeconds > 0) {
          setActiveTool('radar');
        } else {
          setActiveTool(null);
        }
        break;
      case 3:
        if (_hasMap && _mapRemainingSeconds > 0) {
          setActiveTool('map');
        } else {
          setActiveTool(null);
        }
        break;
      default:
        setActiveTool(null);
        break;
    }
    notifyListeners();
  }

  /// Define qual ferramenta está aberta/visível.
  /// A contagem só roda para a ferramenta aberta. Se fechar ou trocar, a contagem pausa.
  void setActiveTool(String? toolType) {
    if (_activeTool == toolType) return;

    // Sincroniza o uso da ferramenta anterior
    if (_activeTool != null && _unsyncedSeconds > 0) {
      _syncToolUsageSilently(_activeTool!, _unsyncedSeconds);
      _unsyncedSeconds = 0;
    }

    _activeToolTimer?.cancel();
    _activeTool = toolType;

    if (_activeTool != null) {
      _startActiveToolTimer();
    }
    notifyListeners();
  }

  void _startActiveToolTimer() {
    _activeToolTimer?.cancel();
    _activeToolTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final current = _activeTool;
      if (current == null) {
        timer.cancel();
        return;
      }

      int remaining = getToolRemainingSeconds(current);
      if (remaining > 0) {
        remaining--;
        _setToolRemainingSeconds(current, remaining);
        _unsyncedSeconds++;

        // Sincroniza a cada 15 segundos de uso ativo ininterrupto
        if (_unsyncedSeconds >= 15) {
          _syncToolUsageSilently(current, _unsyncedSeconds);
          _unsyncedSeconds = 0;
        }
        notifyListeners();
      } else {
        timer.cancel();
        onToolTimeUp(current);
      }
    });
  }

  int getToolRemainingSeconds(String toolType) {
    switch (toolType) {
      case 'ar':
      case 'compass':
        return _arRemainingSeconds;
      case 'radar':
        return _radarRemainingSeconds;
      case 'map':
        return _mapRemainingSeconds;
      default:
        return 0;
    }
  }

  void _setToolRemainingSeconds(String toolType, int seconds) {
    switch (toolType) {
      case 'ar':
      case 'compass':
        _arRemainingSeconds = seconds;
        break;
      case 'radar':
        _radarRemainingSeconds = seconds;
        break;
      case 'map':
        _mapRemainingSeconds = seconds;
        break;
    }
    _saveLocalToolRemaining(toolType, seconds);
  }

  Future<void> _saveLocalToolRemaining(String toolType, int seconds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('tool_remaining_${_currentEnigma.id}_$toolType', seconds);
    } catch (_) {}
  }

  Future<int?> _loadLocalToolRemaining(String toolType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt('tool_remaining_${_currentEnigma.id}_$toolType');
    } catch (_) {
      return null;
    }
  }

  Future<void> _syncToolUsageSilently(String toolType, int usedSeconds) async {
    try {
      await _enigmaRepository.callEnigmaFunction('syncToolUsage', {
        'eventId': event.id,
        'phaseOrder': phase.order,
        'enigmaId': _currentEnigma.id,
        'toolType': toolType,
        'usedSeconds': usedSeconds,
      });
    } catch (_) {}
  }

  void updateArRemainingSeconds(int seconds) {
    _arRemainingSeconds = seconds;
    _saveLocalToolRemaining('ar', seconds);
    notifyListeners();
  }

  void updateRadarRemainingSeconds(int seconds) {
    _radarRemainingSeconds = seconds;
    _saveLocalToolRemaining('radar', seconds);
    notifyListeners();
  }

  void updateMapRemainingSeconds(int seconds) {
    _mapRemainingSeconds = seconds;
    _saveLocalToolRemaining('map', seconds);
    notifyListeners();
  }

  void onRadarTimeUp(BuildContext context) {
    onToolTimeUp('radar', context: context);
  }

  void onMapTimeUp(BuildContext context) {
    onToolTimeUp('map', context: context);
  }

  void onToolTimeUp(String toolType, {BuildContext? context}) {
    switch (toolType) {
      case 'ar':
        _hasAr = false;
        _arRemainingSeconds = 0;
        break;
      case 'radar':
        _hasRadar = false;
        _radarRemainingSeconds = 0;
        break;
      case 'map':
        _hasMap = false;
        _mapRemainingSeconds = 0;
        break;
    }
    _activeTool = null;
    _activeToolTimer?.cancel();
    _consumeToolSilently(toolType);
    setSelectedTacticalTab(0);
    notifyListeners();

    if (context != null && context.mounted) {
      final label = toolType == 'ar' ? 'Visão AR' : toolType;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Os 15 minutos de uso de $label se esgotaram!'),
          backgroundColor: AppColors.amareloVale,
        ),
      );
    }
  }

  void onArTimeUp(BuildContext context) {
    onToolTimeUp('ar', context: context);
  }

  /// Inicializa o estado do enigma carregando GPS, dicas e status remoto
  Future<void> resetEnigmaState(BuildContext context) async {
    _locationSubscription?.cancel();
    _statusPollTimer?.cancel();
    _activeToolTimer?.cancel();
    _activeTool = null;
    _unsyncedSeconds = 0;

    _distance = null;
    _isNear = false;
    _isBlocked = false;
    _isLoading = true;
    _hasAr = false;
    _hasMap = false;
    _hasRadar = false;
    _destinationLocation = null;
    _arRemainingSeconds = 900;
    _radarRemainingSeconds = 900;
    _mapRemainingSeconds = 900;
    _isLoadingHints = true;
    notifyListeners();

    try {
      if (_currentEnigma.location != null && context.mounted) {
        await initializeGpsListener(context);
      }
      await loadHints();
      if (context.mounted) {
        await fetchInitialStatus(context);
      }
    } catch (e) {
      debugPrint("Erro na inicialização do enigma: $e");
      if (context.mounted) {
        await loadOfflineCache(context);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Carrega informações do cache local caso a rede falhe
  Future<void> loadOfflineCache(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('enigma_cache_${_currentEnigma.id}');
      if (cached != null) {
        final statusData = Map<String, dynamic>.from(jsonDecode(cached));
        _hintsPurchased = List<String>.from(statusData['hintsPurchased'] ?? []);
        _isBlocked = statusData['isBlocked'] ?? false;
        _hasAr = (statusData['hasAr'] ?? statusData['hasCompass']) == true;
        _hasMap = statusData['hasMap'] == true;
        _hasRadar = statusData['hasRadar'] == true;
        _arEnabledFromServer = statusData['arEnabled'] as bool?;
        _radarEnabledFromServer = statusData['radarEnabled'] as bool?;
        _mapEnabledFromServer = statusData['mapEnabled'] as bool?;
        _arPrice = ((statusData['arPrice'] ?? statusData['compassPrice']) as num?)?.toDouble() ?? _currentEnigma.arPrice;
        if (_arPrice == 0.0) _arPrice = 15.0;
        _radarPrice = (statusData['radarPrice'] as num?)?.toDouble() ?? _currentEnigma.radarPrice;
        _mapPrice = (statusData['mapPrice'] as num?)?.toDouble() ?? _currentEnigma.mapPrice;

        final localAr = await _loadLocalToolRemaining('ar');
        final localRadar = await _loadLocalToolRemaining('radar');
        final localMap = await _loadLocalToolRemaining('map');

        _arRemainingSeconds = localAr ?? ((statusData['arRemainingSeconds'] ?? statusData['compassRemainingSeconds']) as num?)?.toInt() ?? 900;
        _radarRemainingSeconds = localRadar ?? (statusData['radarRemainingSeconds'] as num?)?.toInt() ?? 900;
        _mapRemainingSeconds = localMap ?? (statusData['mapRemainingSeconds'] as num?)?.toInt() ?? 900;

        if (statusData['destinationLocation'] != null) {
          _destinationLocation = {
            'latitude': (statusData['destinationLocation']['latitude'] as num).toDouble(),
            'longitude': (statusData['destinationLocation']['longitude'] as num).toDouble(),
          };
        }

        if (statusData['enableToolTimer'] != null || statusData['enableFakeTargets'] != null) {
          _currentEnigma = _currentEnigma.copyWith(
            enableToolTimer: statusData['enableToolTimer'] != null
                ? statusData['enableToolTimer'] == true
                : _currentEnigma.enableToolTimer,
            enableFakeTargets: statusData['enableFakeTargets'] != null
                ? statusData['enableFakeTargets'] == true
                : _currentEnigma.enableFakeTargets,
          );
        }
        _wrongAttempts = (statusData['wrongAttempts'] as num?)?.toInt() ?? 0;
        await _loadCachedHints(prefs);
        notifyListeners();

        if (_isBlocked && statusData['cooldownUntil'] != null && context.mounted) {
          handleCooldown(statusData['cooldownUntil'], context);
        }
      } else {
        await _loadCachedHints(prefs);
        notifyListeners();
      }
    } catch (_) {}
  }

  List<ParseObject> _parseHintsList(List<dynamic> list) {
    return list.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      return ParseObject('Hint')
        ..objectId = map['id'] ?? map['objectId']
        ..set('order', map['order'] ?? 1)
        ..set('title', map['title'])
        ..set('price', map['price'])
        ..set('type', map['type'])
        ..set('description', map['description'])
        ..set('data', map['data']);
    }).toList();
  }

  Future<void> _loadCachedHints([SharedPreferences? existingPrefs]) async {
    try {
      final prefs = existingPrefs ?? await SharedPreferences.getInstance();
      final cachedHints = prefs.getString('enigma_hints_cache_${_currentEnigma.id}');
      if (cachedHints != null) {
        final decoded = jsonDecode(cachedHints);
        if (decoded is List) {
          _hintsList = _parseHintsList(decoded);
        }
      }
    } catch (_) {}
  }

  /// Busca a lista de dicas cadastradas via Cloud Function (SecOps Zero Trust)
  Future<void> loadHints() async {
    try {
      final response = await _enigmaRepository.callFunction('getEnigmaHints', {
        'enigmaId': _currentEnigma.id,
        'eventId': event.id,
      });

      if (response.success && response.result is List) {
        final list = response.result as List;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'enigma_hints_cache_${_currentEnigma.id}',
            jsonEncode(list),
          );
        } catch (_) {}
        _hintsList = _parseHintsList(list);
      }
    } catch (e) {
      debugPrint("Erro ao carregar dicas: $e");
      _isOfflineMode = true;
      await _loadCachedHints();
    } finally {
      _isLoadingHints = false;
      notifyListeners();
    }
  }

  /// Busca o status atualizado do enigma via Cloud Function
  Future<void> fetchInitialStatus(BuildContext context) async {
    try {
      final result = await _enigmaRepository.callEnigmaFunction('getStatus', {
        'eventId': event.id,
        'phaseOrder': phase.order,
        'enigmaId': _currentEnigma.id,
      });

      if (result.success && result.result != null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'enigma_cache_${_currentEnigma.id}',
            jsonEncode(result.result),
          );
        } catch (_) {}

        final statusData = Map<String, dynamic>.from(result.result);
        _hintsPurchased = List<String>.from(statusData['hintsPurchased'] ?? []);
        _isBlocked = statusData['isBlocked'] ?? false;
        _hasAr = (statusData['hasAr'] ?? statusData['hasCompass']) == true;
        _hasMap = statusData['hasMap'] == true;
        _hasRadar = statusData['hasRadar'] == true;
        _arEnabledFromServer = statusData['arEnabled'] as bool?;
        _radarEnabledFromServer = statusData['radarEnabled'] as bool?;
        _mapEnabledFromServer = statusData['mapEnabled'] as bool?;
        _arPrice = ((statusData['arPrice'] ?? statusData['compassPrice']) as num?)?.toDouble() ?? _currentEnigma.arPrice;
        if (_arPrice == 0.0) _arPrice = 15.0;
        _radarPrice = (statusData['radarPrice'] as num?)?.toDouble() ?? _currentEnigma.radarPrice;
        _mapPrice = (statusData['mapPrice'] as num?)?.toDouble() ?? _currentEnigma.mapPrice;

        final remoteAr = ((statusData['arRemainingSeconds'] ?? statusData['compassRemainingSeconds']) as num?)?.toInt() ??
            (statusData['toolTimes']?['ar'] as num?)?.toInt() ??
            (statusData['toolTimes']?['compass'] as num?)?.toInt() ?? 900;
        final remoteRadar = (statusData['radarRemainingSeconds'] as num?)?.toInt() ??
            (statusData['toolTimes']?['radar'] as num?)?.toInt() ?? 900;
        final remoteMap = (statusData['mapRemainingSeconds'] as num?)?.toInt() ??
            (statusData['toolTimes']?['map'] as num?)?.toInt() ?? 900;

        final localAr = await _loadLocalToolRemaining('ar');
        final localRadar = await _loadLocalToolRemaining('radar');
        final localMap = await _loadLocalToolRemaining('map');

        // Pega o menor valor para segurança anti-burla (Zero Trust)
        _arRemainingSeconds = (localAr != null && localAr < remoteAr) ? localAr : remoteAr;
        _radarRemainingSeconds = (localRadar != null && localRadar < remoteRadar) ? localRadar : remoteRadar;
        _mapRemainingSeconds = (localMap != null && localMap < remoteMap) ? localMap : remoteMap;

        if (statusData['destinationLocation'] != null) {
          _destinationLocation = {
            'latitude': (statusData['destinationLocation']['latitude'] as num).toDouble(),
            'longitude': (statusData['destinationLocation']['longitude'] as num).toDouble(),
          };
        }

        if (statusData['enableToolTimer'] != null || statusData['enableFakeTargets'] != null) {
          _currentEnigma = _currentEnigma.copyWith(
            enableToolTimer: statusData['enableToolTimer'] != null
                ? statusData['enableToolTimer'] == true
                : _currentEnigma.enableToolTimer,
            enableFakeTargets: statusData['enableFakeTargets'] != null
                ? statusData['enableFakeTargets'] == true
                : _currentEnigma.enableFakeTargets,
          );
        }
        _isOfflineMode = false;
        _wrongAttempts = (statusData['wrongAttempts'] as num?)?.toInt() ?? 0;
        notifyListeners();

        if (_isBlocked && statusData['cooldownUntil'] != null && context.mounted) {
          handleCooldown(statusData['cooldownUntil'], context);
        }
      }
    } catch (e) {
      debugPrint("Erro ao buscar status: $e");
      _isOfflineMode = true;
      notifyListeners();
    }
  }

  /// Trata a contagem regressiva de cooldown e exibe o diálogo de bloqueio
  void handleCooldown(dynamic rawCooldown, BuildContext context) {
    if (rawCooldown == null) return;
    DateTime? cooldownUntil;
    if (rawCooldown is num) {
      cooldownUntil = DateTime.fromMillisecondsSinceEpoch(rawCooldown.toInt());
    } else if (rawCooldown is String) {
      final asNum = num.tryParse(rawCooldown);
      if (asNum != null) {
        cooldownUntil = DateTime.fromMillisecondsSinceEpoch(asNum.toInt());
      } else {
        cooldownUntil = DateTime.tryParse(rawCooldown);
      }
    } else if (rawCooldown is DateTime) {
      cooldownUntil = rawCooldown;
    }

    if (cooldownUntil != null && cooldownUntil.isAfter(DateTime.now())) {
      final targetCooldown = cooldownUntil;
      _isBlocked = true;
      notifyListeners();

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => CooldownDialog(
          cooldownUntil: targetCooldown,
          eventId: event.id,
          onCooldownFinished: () {
            _isBlocked = false;
            notifyListeners();
          },
        ),
      );
    }
  }

  void _processPosition(Position currentLocation, [BuildContext? context]) {
    _lastKnownLat = currentLocation.latitude;
    _lastKnownLng = currentLocation.longitude;
    if (_currentEnigma.location == null) return;

    if (currentLocation.isMocked) {
      _distance = null;
      _isNear = false;
      notifyListeners();

      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Fake GPS detectado!'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      try {
        _enigmaRepository.callFunction('reportFraud', {
          'eventId': event.id,
          'enigmaId': _currentEnigma.id,
          'reason': 'Fake GPS Detectado',
        });
      } catch (_) {}
      return;
    }

    final distanceInMeters = Geolocator.distanceBetween(
      currentLocation.latitude,
      currentLocation.longitude,
      _currentEnigma.location!.latitude,
      _currentEnigma.location!.longitude,
    );

    _distance = distanceInMeters;
    _gpsAccuracy = currentLocation.accuracy;
    _isNear = distanceInMeters <= 100;
    _hasGpsPermission = true;
    _gpsStatusMessage = null;
    HapticProximityService().updateDistance(distanceInMeters);
    notifyListeners();
  }

  /// Pausa o monitoramento contínuo de GPS e háptico quando o app vai para segundo plano.
  void pauseGps() {
    _locationSubscription?.cancel();
    _locationSubscription = null;
    HapticProximityService().stop();
  }

  /// Retoma o monitoramento de GPS ao voltar ao primeiro plano.
  Future<void> resumeGps(BuildContext context) async {
    if (_locationSubscription == null && context.mounted) {
      await initializeGpsListener(context);
    }
  }

  /// Força recalibração do satélite GPS e atualização imediata da distância.
  Future<void> recalibrateGps(BuildContext context) async {
    HapticFeedback.selectionClick();
    SoundService.playClick();
    _gpsStatusMessage = 'Recalibrando sinal de satélite...';
    notifyListeners();
    _locationSubscription?.cancel();
    _locationSubscription = null;
    await initializeGpsListener(context);
  }

  /// Inicializa o listener de GPS para cálculo de distância e anti-fraude
  Future<void> initializeGpsListener(BuildContext context) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _hasGpsPermission = false;
        _gpsStatusMessage = kIsWeb
            ? 'Ative a localização no navegador / sistema operacional.'
            : 'O GPS está desativado. Ative a localização.';
        notifyListeners();

        if (!kIsWeb) {
          await Geolocator.openLocationSettings();
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('⚠️ $_gpsStatusMessage'),
              backgroundColor: AppColors.amareloVale,
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _hasGpsPermission = false;
          _gpsStatusMessage = kIsWeb
              ? 'Permissão de localização não concedida. Toque para autorizar.'
              : 'Permissão de localização negada.';
          notifyListeners();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(kIsWeb
                    ? '⚠️ Permissão de localização necessária. Autorize o acesso no navegador para rastrear o enigma.'
                    : '⚠️ Permissão de localização é necessária para localizar o enigma.'),
                backgroundColor: AppColors.amareloVale,
              ),
            );
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _hasGpsPermission = false;
        _gpsStatusMessage = kIsWeb
            ? 'Localização bloqueada no navegador. Permita no cadeado da URL.'
            : 'Permissão negada permanentemente nas configurações.';
        notifyListeners();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(kIsWeb
                  ? '⚠️ Permissão bloqueada no navegador. Clique no ícone de cadeado / configurações do site na barra de endereços para permitir.'
                  : '⚠️ Permissão de localização negada permanentemente. Habilite nas configurações do sistema.'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
        return;
      }

      _hasGpsPermission = true;
      _gpsStatusMessage = null;
      notifyListeners();

      // 1. Obter fix inicial imediatamente (evita ficar aguardando watchPosition)
      try {
        final initialPos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
            timeLimit: Duration(seconds: kIsWeb ? 20 : 12),
          ),
        );
        _processPosition(initialPos, context.mounted ? context : null);
      } catch (e) {
        debugPrint('⚠️ Erro ao obter posição inicial no controller: $e');
        if (kIsWeb) {
          try {
            final fallbackPos = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.low,
                timeLimit: Duration(seconds: 15),
              ),
            );
            _processPosition(fallbackPos, context.mounted ? context : null);
          } catch (_) {}
        }
      }

      // 2. Iniciar o stream contínuo de atualizações
      _locationSubscription?.cancel();
      _locationSubscription = Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
          distanceFilter: kIsWeb ? 0 : 1,
        ),
      ).listen(
        (Position currentLocation) {
          _processPosition(currentLocation, context.mounted ? context : null);
        },
        onError: (e) {
          debugPrint('⚠️ Erro no stream de localização: $e');
        },
      );
    } catch (e) {
      debugPrint('⚠️ Erro ao inicializar GPS Listener: $e');
    }
  }

  /// Compra de ferramentas (bússola ou mapa)
  Future<void> handleToolPurchase(String toolType, BuildContext context) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _enigmaRepository.callEnigmaFunction(
        'purchaseTool',
        {'eventId': event.id, 'enigmaId': _currentEnigma.id, 'toolType': toolType},
      );

      final data = Map<String, dynamic>.from(result.result);

      if (data['success'] ?? false) {
        _setToolRemainingSeconds(toolType, 900);
        switch (toolType) {
          case 'ar':
            _hasAr = true;
            _arRemainingSeconds = 900;
            setSelectedTacticalTab(1);
            break;
          case 'radar':
            _hasRadar = true;
            _radarRemainingSeconds = 900;
            setSelectedTacticalTab(2);
            break;
          case 'map':
            _hasMap = true;
            _mapRemainingSeconds = 900;
            setSelectedTacticalTab(3);
            break;
        }
        if (context.mounted) {
          await fetchInitialStatus(context);
        }
        if (context.mounted) {
          EnigmaDialogs.showToolActivated(context, toolType);
        }
      }
    } on ParseError catch (e) {
      if (e.message.contains('saldo') == true ||
          e.message.contains('Saldo insuficiente') == true) {
        if (context.mounted) {
          EnigmaDialogs.showInsufficientFunds(
            context,
            onPaymentSuccess: () {
              if (context.mounted) fetchInitialStatus(context);
            },
          );
        }
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Consome a ferramenta sem exibir diálogo
  Future<void> _consumeToolSilently(String toolType) async {
    try {
      await _enigmaRepository.callEnigmaFunction('consumeTool', {
        'eventId': event.id,
        'phaseOrder': phase.order,
        'enigmaId': _currentEnigma.id,
        'toolType': toolType,
      });
    } catch (_) {}
  }

  /// Executa ações do enigma (validação de código, compra de dica, etc.)
  Future<void> handleAction(
    String action, {
    required BuildContext context,
    String? code,
    String? toolType,
    String? hintId,
    required VoidCallback onEnigmaSolved,
    required VoidCallback onShake,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      double? currentLat;
      double? currentLng;

      // Validação Geográfica para o Anti-Fraude
      bool isMockLocation = false;
      if (action == 'validateCode' || action == 'verify_code' || action == 'scan_enigma') {
        final shieldResult = await LocationShieldService().getVerifiedPosition();
        if (!shieldResult.isSafe) {
          if (shieldResult.isMocked) {
            try {
              _enigmaRepository.callFunction('reportFraud', {
                'eventId': event.id,
                'enigmaId': _currentEnigma.id,
                'reason': 'Fake GPS Detectado no Scan',
              });
            } catch (_) {}
            throw 'Localização simulada detectada! Desative apps de Fake GPS para jogar.';
          }
          throw shieldResult.errorMessage ?? 'É necessário ativar o GPS para validar o enigma.';
        }
        currentLat = shieldResult.position?.latitude;
        currentLng = shieldResult.position?.longitude;
        isMockLocation = shieldResult.isMocked;
      }

      final result = await _enigmaRepository.callEnigmaFunction(action, {
        'eventId': event.id,
        'phaseOrder': phase.order,
        'enigmaId': _currentEnigma.id,
        'code': ?code,
        'toolType': ?toolType,
        'hintId': ?hintId,
        'latitude': ?currentLat,
        'longitude': ?currentLng,
        'isMocked': isMockLocation,
      });

      final data = Map<String, dynamic>.from(result.result);
      final success = data['success'] ?? false;

      if (success) {
        if (action == 'consumeTool') {
          return;
        } else if (action == 'purchaseHint') {
          SoundService.playUnlock();
          if (context.mounted) {
            await Future.wait([
              fetchInitialStatus(context),
              loadHints(),
            ]);
          }
        } else if (action == 'validateCode') {
          final nextStep = data['nextStep'] != null
              ? Map<String, dynamic>.from(data['nextStep'])
              : null;
          if (nextStep == null) return;

          switch (nextStep['type']) {
            case 'find_and_win_complete':
              SoundService.playReward();
              _markCurrentChestClosed();
              final double prizeWon = (nextStep['prizeWon'] is num)
                  ? (nextStep['prizeWon'] as num).toDouble()
                  : (double.tryParse(nextStep['prizeWon']?.toString() ?? '0') ?? 0.0);
              final nextOpenChest = orderedFindAndWinEnigmas
                  .where((e) => e.status != 'closed' && e.id != _currentEnigma.id)
                  .firstOrNull;
              if (context.mounted) {
                await EnigmaDialogs.showChestWon(
                  context,
                  prizeWon: prizeWon,
                  onDismiss: () {
                    onEnigmaSolved();
                    if (nextOpenChest != null && context.mounted) {
                      switchEnigma(nextOpenChest, context);
                    } else if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                );
              }
              break;

            case 'event_complete':
              final double prizeWon = (nextStep['prizeWon'] is num)
                  ? (nextStep['prizeWon'] as num).toDouble()
                  : (double.tryParse(nextStep['prizeWon']?.toString() ?? '0') ?? 0.0);
              final bool isWinner = nextStep['isWinner'] == true;
              if (isWinner) {
                SoundService.playVictory();
              } else {
                SoundService.playSuccess();
              }
              final String winnerName = (nextStep['winnerName'] ??
                      event.winnerName ??
                      'Outro explorador')
                  .toString();
              final List<PhaseModel> allPhases =
                  await _eventService.getPhasesForEvent(event.id);

              if (context.mounted) {
                if (isWinner) {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (context) => WinnerCertificateScreen(
                        event: event,
                        prizeWon: prizeWon,
                        allPhases: allPhases,
                      ),
                    ),
                  );
                } else {
                  await EnigmaDialogs.showJourneyCompleted(
                    context,
                    event: event,
                    winnerName: winnerName,
                    onDismiss: () => Navigator.of(context).pop(),
                  );
                }
              }
              break;

            case 'next_enigma':
              SoundService.playSuccess();
              if (nextStep['enigmaData'] != null &&
                  nextStep['enigmaData'] is Map &&
                  (nextStep['enigmaData'] as Map).isNotEmpty) {
                final nextEnigma = EnigmaModel.fromMap(
                  Map<String, dynamic>.from(nextStep['enigmaData']),
                );
                if (context.mounted) {
                  await EnigmaDialogs.showNextEnigmaUnlocked(
                    context,
                    onNextPressed: () async {
                      _currentEnigma = nextEnigma;
                      notifyListeners();
                      await resetEnigmaState(context);
                    },
                  );
                }
              } else if (phase.id == 'find_and_win' || event.eventType == 'find_and_win') {
                _markCurrentChestClosed();
                final double prizeWon = (nextStep['prizeWon'] is num)
                    ? (nextStep['prizeWon'] as num).toDouble()
                    : (double.tryParse(nextStep['prizeWon']?.toString() ?? '0') ?? 0.0);
                final nextOpenChest = orderedFindAndWinEnigmas
                    .where((e) => e.status != 'closed' && e.id != _currentEnigma.id)
                    .firstOrNull;
                if (context.mounted) {
                  await EnigmaDialogs.showChestWon(
                    context,
                    prizeWon: prizeWon,
                    onDismiss: () {
                      onEnigmaSolved();
                      if (nextOpenChest != null && context.mounted) {
                        switchEnigma(nextOpenChest, context);
                      } else if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                  );
                }
              }
              break;

            case 'phase_complete':
              SoundService.playVictory();
              if (context.mounted) {
                showCompletionDialog(
                  context,
                  isPhaseComplete: true,
                  onOkPressed: () {
                    Navigator.of(context).pop();
                    onEnigmaSolved();
                    Navigator.of(context).pop();
                  },
                );
              }
              break;
          }
        }
      } else {
        SoundService.playError();
        final message = data['message'] ?? 'Ação falhou.';
        if (action == 'validateCode') onShake();

        if (data['alreadyClaimed'] == true) {
          _markCurrentChestClosed();
          refreshFindAndWinEnigmas();
          final nextOpen = orderedFindAndWinEnigmas
              .where((e) => e.status != 'closed' && e.id != _currentEnigma.id)
              .firstOrNull;
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message),
                backgroundColor: AppColors.amareloVale,
                action: nextOpen != null
                    ? SnackBarAction(
                        label: 'PRÓXIMO BAÚ',
                        textColor: Colors.black,
                        onPressed: () => switchEnigma(nextOpen, context),
                      )
                    : null,
              ),
            );
          }
          return;
        }

        if (data['attemptsUsed'] is num) {
          _wrongAttempts = (data['attemptsUsed'] as num).toInt();
        }

        if (data['cooldownUntil'] != null && context.mounted) {
          _wrongAttempts = 0;
          handleCooldown(data['cooldownUntil'], context);
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: data['attemptsRemaining'] != null
                  ? const Color(0xFF925D16)
                  : AppColors.danger,
            ),
          );
        }
      }
    } on ParseError catch (e) {
      if (action == 'validateCode') SoundService.playError();
      if (e.message.contains('saldo') == true ||
          e.message.contains('Saldo insuficiente') == true) {
        if (context.mounted) {
          EnigmaDialogs.showInsufficientFunds(
            context,
            onPaymentSuccess: () {
              if (context.mounted) fetchInitialStatus(context);
            },
          );
        }
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
        );
      }
    } catch (e) {
      if (action == 'validateCode') SoundService.playError();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    HapticProximityService().stop();
    if (_activeTool != null && _unsyncedSeconds > 0) {
      _syncToolUsageSilently(_activeTool!, _unsyncedSeconds);
      _unsyncedSeconds = 0;
    }
    _activeToolTimer?.cancel();
    _locationSubscription?.cancel();
    _statusPollTimer?.cancel();
    _findAndWinRefreshTimer?.cancel();
    super.dispose();
  }
}
