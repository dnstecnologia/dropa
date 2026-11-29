import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_admin_mobile/features/auth/screens/forgot_password_screen.dart';
import 'package:oenigma/app_admin_mobile/features/auth/screens/signup_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_home_shell.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final String? initialErrorMessage;

  const LoginScreen({super.key, this.initialErrorMessage});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _isPasswordVisible = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _errorMessage = widget.initialErrorMessage;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final authRepository = ref.read(authRepositoryProvider);
    final error = await authRepository.signInCreatorWithEmailAndPassword(
      _emailController.text.trim(),
      _passwordController.text.trim(),
    );

    if (!mounted) return;

    if (error != null) {
      setState(() {
        _errorMessage = error;
        _isLoading = false;
      });
      showStudioSnackBar(context, error, isError: true);
    } else {
      setState(() => _isLoading = false);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const CreatorHomeShell()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StudioScaffold(
      body: SafeArea(
        child: Column(
          children: [
            const StudioGlassHeader(
              title: 'STUDIO CREATOR',
              badgeLabel: 'MODO CRIADOR • MOBILE',
              badgeIcon: FontAwesomeIcons.wandMagicSparkles,
              badgeColor: AppColors.amareloVale,
              showBackButton: false,
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildHeroBadge(),
                      const SizedBox(height: 24),
                      _buildLoginCard(),
                      const SizedBox(height: 20),
                      _buildSignUpRow(),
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

  Widget _buildHeroBadge() {
    return Column(
      children: [
        Container(
          width: 82,
          height: 82,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: EnigmaStudioTokens.surface,
            boxShadow: [
              BoxShadow(
                color: AppColors.verdeVale.withValues(alpha: 0.22),
                blurRadius: 20,
              ),
              BoxShadow(
                color: AppColors.amareloVale.withValues(alpha: 0.16),
                blurRadius: 16,
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/compass_icon.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'FORJA DE EXPEDIÇÕES',
          textAlign: TextAlign.center,
          style: GoogleFonts.cinzel(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Crie, configure e publique eventos e enigmas diretamente do seu celular.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: EnigmaStudioTokens.mutedText,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.amareloVale.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.amareloVale.withValues(alpha: 0.35),
            ),
          ),
          child: Text(
            'ACESSO ISOLADO • E-MAIL E SENHA DO CRIADOR',
            textAlign: TextAlign.center,
            style: GoogleFonts.cinzel(
              color: AppColors.amareloVale,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard() {
    return StudioCard(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.circleExclamation,
                      color: AppColors.danger,
                      size: 14,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            StudioTextField(
              controller: _emailController,
              label: 'E-mail do Criador',
              hint: 'criador@oenigma.com',
              icon: FontAwesomeIcons.envelope,
              iconColor: AppColors.verdeVale,
              keyboardType: TextInputType.emailAddress,
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Informe seu e-mail.';
                }
                if (!val.contains('@')) return 'E-mail inválido.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            StudioTextField(
              controller: _passwordController,
              label: 'Senha',
              hint: '••••••',
              icon: FontAwesomeIcons.lock,
              iconColor: AppColors.amareloVale,
              obscureText: !_isPasswordVisible,
              suffixIcon: IconButton(
                icon: FaIcon(
                  _isPasswordVisible
                      ? FontAwesomeIcons.eyeSlash
                      : FontAwesomeIcons.eye,
                  color: EnigmaStudioTokens.mutedText,
                  size: 14,
                ),
                onPressed: () {
                  setState(() => _isPasswordVisible = !_isPasswordVisible);
                },
              ),
              validator: (val) {
                if (val == null || val.isEmpty) return 'Informe sua senha.';
                if (val.length < 6) return 'Mínimo de 6 caracteres.';
                return null;
              },
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ForgotPasswordScreen(),
                          ),
                        );
                      },
                child: Text(
                  'Esqueceu a senha?',
                  style: GoogleFonts.inter(
                    color: AppColors.amareloVale,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            StudioPrimaryButton(
              label: 'ENTRAR NO ESTÚDIO',
              icon: FontAwesomeIcons.rightToBracket,
              isLoading: _isLoading,
              onPressed: _handleLogin,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignUpRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Ainda não é parceiro? ',
          style: GoogleFonts.inter(
            color: EnigmaStudioTokens.mutedText,
            fontSize: 12.5,
          ),
        ),
        TextButton(
          onPressed: _isLoading
              ? null
              : () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SignUpScreen()),
                  );
                },
          child: Text(
            'CADASTRAR-SE',
            style: GoogleFonts.cinzel(
              color: AppColors.amareloVale,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.7,
            ),
          ),
        ),
      ],
    );
  }
}
