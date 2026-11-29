import 'dart:async';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:oenigma/app_cliente/features/home/providers/deep_link_provider.dart';
import 'package:oenigma/core/utils/identity_validators.dart';

class AuthRepository {
  final StreamController<ParseUser?> _authStateController =
      StreamController<ParseUser?>.broadcast();

  Stream<ParseUser?> get authStateChanges => _authStateController.stream;

  ParseUser? _currentUser;
  ParseUser? get currentUser => _currentUser;

  AuthRepository() {
    _initCurrentUser();
  }

  static bool isPlayerAccount(ParseUser? user) {
    if (user == null) return false;
    final isAdmin = user.get<bool>('isAdmin') ?? false;
    final role = (user.get<String>('role') ?? 'player').toLowerCase();
    return !isAdmin && role == 'player';
  }

  Future<void> _initCurrentUser() async {
    try {
      final user = await ParseUser.currentUser() as ParseUser?;
      if (user != null && user.sessionToken != null && isPlayerAccount(user)) {
        final response = await ParseUser.getCurrentUserFromServer(
          user.sessionToken!,
        );
        if ((response?.success ?? false) && response?.result is ParseUser) {
          final fresh = response!.result as ParseUser;
          _currentUser = isPlayerAccount(fresh) ? fresh : null;
        } else {
          _currentUser = null;
        }
      } else {
        if (user != null && !isPlayerAccount(user)) {
          await ParseCoreData().getStore().remove('ParseStoreUser');
        }
        _currentUser = null;
      }
    } catch (_) {
      _currentUser = null;
    }
    _authStateController.add(_currentUser);
  }

  Future<ParseUser?> reloadUser() async {
    final user = await ParseUser.currentUser() as ParseUser?;
    if (user != null && user.sessionToken != null && isPlayerAccount(user)) {
      final response = await ParseUser.getCurrentUserFromServer(
        user.sessionToken!,
      );
      if ((response?.success ?? false) && response?.result is ParseUser) {
        final fresh = response!.result as ParseUser;
        if (isPlayerAccount(fresh)) {
          _currentUser = fresh;
          _authStateController.add(_currentUser);
          return _currentUser;
        }
      }
    }
    return _currentUser;
  }

  Future<String?> _hydrateSessionFromToken(String? sessionToken) async {
    if (sessionToken == null || sessionToken.trim().isEmpty) {
      return 'Sessão inválida retornada pelo servidor.';
    }
    final meResponse = await ParseUser.getCurrentUserFromServer(sessionToken);
    if ((meResponse?.success ?? false) && meResponse?.result is ParseUser) {
      final loggedUser = meResponse!.result as ParseUser;
      if (!isPlayerAccount(loggedUser)) {
        await ParseCoreData().getStore().remove('ParseStoreUser');
        _currentUser = null;
        _authStateController.add(null);
        return 'Esta conta pertence a Criador/Admin e não pode acessar como Explorador.';
      }
      _currentUser = loggedUser;
      _authStateController.add(_currentUser);
      return null;
    }
    return meResponse?.error?.message ?? 'Não foi possível validar a sessão.';
  }

  String? _extractToken(dynamic result) {
    if (result is Map) {
      return result['sessionToken']?.toString();
    }
    return null;
  }

  Future<String?> signInWithCpfAndBirthDate({
    required String cpf,
    required String birthDate,
  }) async {
    try {
      final cleanCpf = IdentityValidators.normalizeCpf(cpf);
      final normBirth = IdentityValidators.normalizeBirthDate(birthDate);

      final response = await ParseCloudFunction('loginWithCpfAndBirthDate')
          .execute(
            parameters: {
              'cpf': cleanCpf,
              'birthDate': normBirth,
            },
          );

      if (response.success) {
        final token = _extractToken(response.result);
        return await _hydrateSessionFromToken(token);
      }
      return response.error?.message ?? 'CPF ou data de nascimento inválidos.';
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signUpPlayer({
    required String fullName,
    required String cpf,
    required String birthDate,
    required String phone,
    String? referralCode,
  }) async {
    try {
      final cleanCpf = IdentityValidators.normalizeCpf(cpf);
      final normBirth = IdentityValidators.normalizeBirthDate(birthDate);
      final effectiveReferral =
          normalizeReferralCode(referralCode) ?? await readPendingReferralCode();

      final response = await ParseCloudFunction('registerPlayerAccount')
          .execute(
            parameters: {
              'fullName': fullName.trim(),
              'cpf': cleanCpf,
              'birthDate': normBirth,
              'phone': phone.trim(),
              'referralCode': ?effectiveReferral,
            },
          );

      if (response.success) {
        await clearPendingReferralCode();
        final token = _extractToken(response.result);
        return await _hydrateSessionFromToken(token);
      }
      return response.error?.message ?? 'Não foi possível concluir o cadastro.';
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signInAdminWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      final user = ParseUser(email.trim(), password.trim(), email.trim());
      final response = await user.login();
      if (response.success) {
        final ParseUser loggedUser = response.result;
        final isAdmin = loggedUser.get<bool>('isAdmin') ?? false;
        final role = loggedUser.get<String>('role') ?? 'player';

        if (role == 'admin' || role == 'creator' || isAdmin) {
          _currentUser = loggedUser;
          _authStateController.add(_currentUser);
          return null;
        } else {
          await loggedUser.logout();
          return 'Acesso negado. Esta conta não possui privilégios de administrador.';
        }
      } else {
        return response.error?.message ?? 'Ocorreu um erro desconhecido.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> signOut() async {
    try {
      final user = await ParseUser.currentUser() as ParseUser?;
      if (user != null) {
        await user.logout();
      } else if (_currentUser != null) {
        await _currentUser!.logout();
      }
    } catch (_) {}
    _currentUser = null;
    _authStateController.add(null);
  }
}
