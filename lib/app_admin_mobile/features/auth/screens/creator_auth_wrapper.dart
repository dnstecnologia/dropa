import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_admin_mobile/features/auth/screens/login_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_home_shell.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/oenigma_admin_logo.dart';

/// Gate de autenticação persistente do Studio Creator Mobile.
class CreatorAuthWrapper extends ConsumerWidget {
  const CreatorAuthWrapper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final authRepo = ref.read(authRepositoryProvider);

    return authState.when(
      data: (user) {
        if (user != null) {
          if (authRepo.isCreatorOrAdmin(user)) {
            return const CreatorHomeShell();
          }
          return const LoginScreen(
            initialErrorMessage:
                'Acesso restrito: sua conta não possui perfil de Criador.',
          );
        }
        return const LoginScreen();
      },
      loading: () => StudioScaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const OEnigmaAdminLogo(
                size: LogoSize.hero,
                isVertical: true,
                badgeLabel: 'STUDIO',
                customSubtitle: 'DROPA STUDIO',
              ),
              const SizedBox(height: 28),
              const CircularProgressIndicator(color: AppColors.amareloVale),
              const SizedBox(height: 14),
              Text(
                'PREPARANDO ESTÚDIO...',
                style: GoogleFonts.cinzel(
                  color: EnigmaStudioTokens.mutedText,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
      error: (_, _) => const LoginScreen(),
    );
  }
}
