import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:oenigma/app_admin_mobile/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final authRepository = ref.read(authRepositoryProvider);
    final error = await authRepository.sendPasswordResetEmail(
      _emailController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      showStudioSnackBar(
        context,
        'E-mail de recuperação enviado! Verifique sua caixa de entrada.',
      );
      Navigator.of(context).pop();
    } else {
      showStudioSnackBar(context, error, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StudioScaffold(
      body: SafeArea(
        child: Column(
          children: [
            const StudioGlassHeader(
              title: 'RECUPERAR SENHA',
              badgeLabel: 'SEGURANÇA',
              badgeIcon: FontAwesomeIcons.shieldHalved,
              badgeColor: AppColors.amareloVale,
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Lottie.asset(
                        'assets/animations/reset_senha.json',
                        height: 180,
                        width: 180,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'PERDEU A SUA CHAVE?',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cinzel(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Informe o e-mail da sua conta de Criador e enviaremos um link para redefinição.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: EnigmaStudioTokens.mutedText,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      StudioCard(
                        padding: const EdgeInsets.all(20),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              StudioTextField(
                                controller: _emailController,
                                label: 'E-mail cadastrado',
                                hint: 'criador@oenigma.com',
                                icon: FontAwesomeIcons.envelope,
                                keyboardType: TextInputType.emailAddress,
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) {
                                    return 'Informe um e-mail.';
                                  }
                                  if (!val.contains('@')) {
                                    return 'E-mail inválido.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              StudioPrimaryButton(
                                label: 'ENVIAR LINK',
                                icon: FontAwesomeIcons.paperPlane,
                                backgroundColor: AppColors.amareloVale,
                                foregroundColor: Colors.black,
                                isLoading: _isLoading,
                                onPressed: _sendResetEmail,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
