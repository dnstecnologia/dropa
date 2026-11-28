import 'dart:async';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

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
    final user = await ParseUser.currentUser() as ParseUser?;
    if (user != null && user.sessionToken != null) {
      final response = await ParseUser.getCurrentUserFromServer(
        user.sessionToken!,
      );
      if (response?.success ?? false) {
        _currentUser = response!.result as ParseUser?;
      } else {
        _currentUser = null;
      }
    }
    _authStateController.add(_currentUser);
  }

  Future<String?> signInCreatorWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      final user = ParseUser(email.trim(), password.trim(), email.trim());
      final response = await user.login();
      if (response.success) {
        final ParseUser loggedUser = response.result;
        if (isCreatorOrAdmin(loggedUser)) {
          _currentUser = loggedUser;
          _authStateController.add(_currentUser);
          return null;
        } else {
          await loggedUser.logout();
          return 'Acesso negado. Esta conta não possui permissão de Criador.';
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
      final user = ParseUser(email.trim(), password.trim(), email.trim());
      user.set('name', fullName);
      user.set('cpf', cpf);
      user.set('birthDate', birthDate);
      user.set('phone', phone);
      user.set('balance', 0);
      user.set('role', 'creator');

      final response = await user.signUp();
      if (response.success) {
        _currentUser = response.result;
        _authStateController.add(_currentUser);
        return null;
      } else {
        return response.error?.message ?? 'Ocorreu um erro desconhecido.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> sendPasswordResetEmail(String email) async {
    try {
      final ParseUser user = ParseUser(null, null, email.trim());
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
    final user = await ParseUser.currentUser() as ParseUser?;
    if (user != null) {
      await user.logout();
    } else if (_currentUser != null) {
      await _currentUser!.logout();
    }
    _currentUser = null;
    _authStateController.add(null);
  }
}
