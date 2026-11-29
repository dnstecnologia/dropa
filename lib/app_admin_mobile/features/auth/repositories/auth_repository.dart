import 'dart:async';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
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

  bool isCreatorOrAdmin(ParseUser? user) {
    if (user == null) return false;
    final isAdmin = user.get<bool>('isAdmin') ?? false;
    final role = (user.get<String>('role') ?? 'player').toLowerCase();
    return isAdmin || role == 'admin' || role == 'creator' || role == 'administrador';
  }

  Future<void> _initCurrentUser() async {
    try {
      final user = await ParseUser.currentUser() as ParseUser?;
      if (user != null && user.sessionToken != null && isCreatorOrAdmin(user)) {
        final response = await ParseUser.getCurrentUserFromServer(
          user.sessionToken!,
        );
        if ((response?.success ?? false) && response?.result is ParseUser) {
          final fresh = response!.result as ParseUser;
          _currentUser = isCreatorOrAdmin(fresh) ? fresh : null;
        } else {
          _currentUser = null;
        }
      } else {
        if (user != null && !isCreatorOrAdmin(user)) {
          await ParseCoreData().getStore().remove('ParseStoreUser');
        }
        _currentUser = null;
      }
    } catch (_) {
      _currentUser = null;
    }
    _authStateController.add(_currentUser);
  }

  Future<String?> signInCreatorWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final user = ParseUser(cleanEmail, password.trim(), cleanEmail);
      final response = await user.login();
      if (response.success) {
        final ParseUser loggedUser = response.result;
        if (isCreatorOrAdmin(loggedUser)) {
          _currentUser = loggedUser;
          _authStateController.add(_currentUser);
          return null;
        } else {
          await loggedUser.logout();
          return 'Acesso negado. Esta conta é apenas de Explorador (Player). Crie seu acesso separado de Criador.';
        }
      } else {
        return response.error?.message ?? 'Falha ao autenticar usuário.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    required String fullName,
    required String cpf,
    required String birthDate,
    required String phone,
  }) async {
    try {
      final cleanCpf = IdentityValidators.normalizeCpf(cpf);
      final normBirth = IdentityValidators.normalizeBirthDate(birthDate);

      final response = await ParseCloudFunction('registerCreatorAccount')
          .execute(
            parameters: {
              'email': email.trim().toLowerCase(),
              'password': password.trim(),
              'fullName': fullName.trim(),
              'cpf': cleanCpf,
              'birthDate': normBirth,
              'phone': phone.trim(),
            },
          );

      if (response.success && response.result is Map) {
        final sessionToken = response.result['sessionToken']?.toString();
        if (sessionToken == null || sessionToken.isEmpty) {
          return 'Falha ao iniciar sessão de Criador.';
        }
        final me = await ParseUser.getCurrentUserFromServer(sessionToken);
        if ((me?.success ?? false) && me?.result is ParseUser) {
          final creator = me!.result as ParseUser;
          if (!isCreatorOrAdmin(creator)) {
            return 'A conta criada não recebeu permissão de Criador.';
          }
          _currentUser = creator;
          _authStateController.add(_currentUser);
          return null;
        }
        return me?.error?.message ?? 'Erro ao carregar perfil de Criador.';
      } else {
        return response.error?.message ?? 'Ocorreu um erro desconhecido.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> sendPasswordResetEmail(String email) async {
    try {
      final ParseUser user = ParseUser(null, null, email.trim().toLowerCase());
      final response = await user.requestPasswordReset();
      if (response.success) {
        return null;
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
