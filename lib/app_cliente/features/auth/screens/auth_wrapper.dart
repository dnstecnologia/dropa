import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oenigma/app_cliente/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_cliente/features/auth/repositories/auth_repository.dart';
import 'package:oenigma/app_cliente/features/home/screens/main_navigation_screen.dart';
import 'package:oenigma/core/utils/app_colors.dart';

class AuthWrapper extends ConsumerWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      data: (user) {
        if (user != null && !AuthRepository.isPlayerAccount(user)) {
          // Isolamento de acesso: sessões Creator/Admin nunca entram como Explorador logado.
          return const MainNavigationScreen();
        }
        return const MainNavigationScreen();
      },
      loading: () => const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: CircularProgressIndicator(color: primaryAmber)),
      ),
      error: (error, stackTrace) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: Text('Erro: $error')),
      ),
    );
  }
}
