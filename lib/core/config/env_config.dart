import 'dart:developer' as dev;
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuração Centralizada de Segredos e Chaves de API (SecOps Zero Trust).
///
/// Todas as chaves podem ser injetadas em tempo de build/execução via:
/// `--dart-define=PARSE_APP_ID=seu_app_id`
/// `--dart-define=PARSE_CLIENT_KEY=sua_client_key`
/// `--dart-define=PARSE_SERVER_URL=https://...`
///
/// OU através de arquivo .env com `--dart-define-from-file=.env`.
class EnvConfig {
  EnvConfig._();

  /// Back4App / Parse Application ID
  static const String parseAppId = String.fromEnvironment(
    'PARSE_APP_ID',
    defaultValue: 'ThUDHY1ayK6ah9JFm9YLHTDF9FKMHTU096eqkDKK',
  );

  /// Back4App / Parse Client Key (Chave pública do cliente, NUNCA MasterKey)
  static const String parseClientKey = String.fromEnvironment(
    'PARSE_CLIENT_KEY',
    defaultValue: 'ZyTU944E8jmtJuDu4lL2mh5tcQR7AErvhL0xNY5d',
  );

  /// URL da API Parse Server
  static const String parseServerUrl = String.fromEnvironment(
    'PARSE_SERVER_URL',
    defaultValue: 'https://parseapi.back4app.com',
  );

  /// URL de LiveQuery do Parse Server
  static const String parseLiveQueryUrl = String.fromEnvironment(
    'PARSE_LIVE_QUERY_URL',
    defaultValue: 'https://parseapi.back4app.com',
  );

  /// Chave da API do Google Maps para renderização de mapa/geolocalização
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyB2XsDjw1-Bee9RCSfgH_e-aokhRq5Hd80',
  );

  /// Mascara chaves sensíveis para logs seguros (SecOps Zero Trust)
  static String mask(String value) {
    if (value.length <= 8) return '****';
    return '${value.substring(0, 4)}...${value.substring(value.length - 4)}';
  }

  /// Inicializa o cliente Parse com as chaves protegidas e armazenamento isolado por perfil/app.
  static Future<void> initializeParse({String storagePrefix = ''}) async {
    dev.log(
      'Inicializando Parse com App ID: ${mask(parseAppId)} | Server: $parseServerUrl | Scope: ${storagePrefix.isEmpty ? "default" : storagePrefix}',
      name: 'EnvConfig',
    );

    CoreStore? coreStore;
    if (storagePrefix.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      coreStore = _ScopedCoreStore(prefs, prefix: storagePrefix);
    }

    await Parse().initialize(
      parseAppId,
      parseServerUrl,
      clientKey: parseClientKey,
      liveQueryUrl: parseLiveQueryUrl.isNotEmpty ? parseLiveQueryUrl : null,
      autoSendSessionId: true,
      coreStore: coreStore,
      debug: false,
    );
  }
}

/// Armazenamento local prefixado por aplicativo (Player / Creator / Admin),
/// evitando que sessões diferentes se sobrescrevam ou misturem no mesmo dispositivo/navegador.
class _ScopedCoreStore implements CoreStore {
  final SharedPreferences _store;
  final String prefix;

  _ScopedCoreStore(this._store, {required this.prefix});

  String _k(String key) => '$prefix$key';

  @override
  Future<bool> clear() async {
    final keysToRemove = _store.getKeys().where((k) => k.startsWith(prefix)).toList();
    bool ok = true;
    for (final k in keysToRemove) {
      final removed = await _store.remove(k);
      if (!removed) ok = false;
    }
    return ok;
  }

  @override
  Future<bool> containsKey(String key) async => _store.containsKey(_k(key));

  @override
  Future<dynamic> get(String key) async => _store.get(_k(key));

  @override
  Future<bool?> getBool(String key) async => _store.getBool(_k(key));

  @override
  Future<double?> getDouble(String key) async => _store.getDouble(_k(key));

  @override
  Future<int?> getInt(String key) async => _store.getInt(_k(key));

  @override
  Future<String?> getString(String key) async => _store.getString(_k(key));

  @override
  Future<List<String>?> getStringList(String key) async =>
      _store.getStringList(_k(key));

  @override
  Future<bool> remove(String key) async => _store.remove(_k(key));

  @override
  Future<void> setBool(String key, bool value) => _store.setBool(_k(key), value);

  @override
  Future<void> setDouble(String key, double value) =>
      _store.setDouble(_k(key), value);

  @override
  Future<void> setInt(String key, int value) => _store.setInt(_k(key), value);

  @override
  Future<void> setString(String key, String value) =>
      _store.setString(_k(key), value);

  @override
  Future<void> setStringList(String key, List<String> values) =>
      _store.setStringList(_k(key), values);
}

