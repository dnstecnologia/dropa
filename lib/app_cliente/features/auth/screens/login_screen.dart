import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_cliente/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_cliente/features/auth/screens/signup_screen.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/utils/identity_validators.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final bool returnToCallerOnSuccess;

  const LoginScreen({super.key, this.returnToCallerOnSuccess = false});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cpfController = TextEditingController();
  final _birthDateController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _cpfController.dispose();
    _birthDateController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final authRepository = ref.read(authRepositoryProvider);
    final error = await authRepository.signInWithCpfAndBirthDate(
      cpf: _cpfController.text,
      birthDate: _birthDateController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.circleExclamation,
                color: Colors.white,
                size: 16,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  error,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
      return;
    }

    if (widget.returnToCallerOnSuccess) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _showAccessHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF131D24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFF1E3A45), width: 1.2),
        ),
        title: Row(
          children: [
            const FaIcon(
              FontAwesomeIcons.shieldHalved,
              color: AppColors.amareloVale,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'ACESSO SEGURO',
                style: GoogleFonts.cinzel(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Sua conta de Explorador é autenticada confirmando o CPF e a Data de Nascimento cadastrados na criação da conta.\n\n• Apenas 1 conta de Explorador é permitida por CPF.\n• Saques via Pix são liberados exclusivamente para o mesmo CPF titular.\n• Contas de Criador possuem acesso separado no Studio Creator.',
          style: GoogleFonts.inter(
            color: AppColors.cinzaMedio,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.verdeVale,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'ENTENDI',
              style: GoogleFonts.cinzel(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1115),
      body: Stack(
        children: [
          Positioned(
            top: -80,
            right: -70,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.verdeVale.withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.amareloVale.withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Navigator.canPop(context)
                          ? GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF131D24),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    width: 1.2,
                                  ),
                                ),
                                child: const Center(
                                  child: FaIcon(
                                    FontAwesomeIcons.chevronLeft,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox(width: 40),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D24),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.verdeVale.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const FaIcon(
                              FontAwesomeIcons.compass,
                              color: AppColors.verdeVale,
                              size: 11,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'EXPLORADOR',
                              style: GoogleFonts.cinzel(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _showAccessHelpDialog,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFF131D24),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.amareloVale.withValues(
                                alpha: 0.35,
                              ),
                              width: 1.2,
                            ),
                          ),
                          child: const Center(
                            child: FaIcon(
                              FontAwesomeIcons.circleQuestion,
                              color: AppColors.amareloVale,
                              size: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 22),
                            _buildLoginCard(),
                            const SizedBox(height: 16),
                            _buildSignUpCallout(),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 92,
          height: 92,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF0A161B),
            boxShadow: [
              BoxShadow(
                color: AppColors.verdeVale.withValues(alpha: 0.32),
                blurRadius: 24,
                spreadRadius: 3,
              ),
              BoxShadow(
                color: AppColors.amareloVale.withValues(alpha: 0.16),
                blurRadius: 18,
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/compass_icon.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'ENIGMA CITY',
          style: GoogleFonts.cinzel(
            fontSize: 25,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.2,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.amareloVale.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.amareloVale.withValues(alpha: 0.35),
            ),
          ),
          child: Text(
            'ACESSO VIA CPF & NASCIMENTO',
            style: GoogleFonts.cinzel(
              fontSize: 9.5,
              letterSpacing: 1.4,
              color: AppColors.amareloVale,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF15222A), Color(0xFF101920)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF1F3C47), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 28),
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  AppColors.verdeVale,
                  AppColors.amareloVale,
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'CONFIRME SUA IDENTIDADE',
                    style: GoogleFonts.cinzel(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Entre sem senha confirmando os dados permanentes da sua conta.',
                    style: GoogleFonts.inter(
                      color: AppColors.cinzaMedio,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildFieldLabel('CPF CADASTRADO', FontAwesomeIcons.idCard),
                  const SizedBox(height: 7),
                  _buildInputField(
                    controller: _cpfController,
                    hintText: '000.000.000-00',
                    icon: FontAwesomeIcons.fingerprint,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      CpfTextInputFormatter(),
                    ],
                    validator: IdentityValidators.validateCpfField,
                  ),
                  const SizedBox(height: 16),
                  _buildFieldLabel(
                    'DATA DE NASCIMENTO',
                    FontAwesomeIcons.calendarDay,
                  ),
                  const SizedBox(height: 7),
                  _buildInputField(
                    controller: _birthDateController,
                    hintText: 'DD/MM/AAAA',
                    icon: FontAwesomeIcons.cakeCandles,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      BirthDateTextInputFormatter(),
                    ],
                    validator: IdentityValidators.validateBirthDateField,
                    onSubmitted: (_) => _isLoading ? null : _handleLogin(),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B1318),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.verdeVale.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.pix,
                          color: Color(0xFF32BCAD),
                          size: 14,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Seus saques Pix são vinculados exclusivamente a este CPF.',
                            style: GoogleFonts.inter(
                              color: const Color(0xFFA9BCC6),
                              fontSize: 11,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: AppColors.gradienteVerdeVale,
                      boxShadow: _isLoading
                          ? []
                          : [
                              BoxShadow(
                                color: AppColors.verdeVale.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                    ),
                    child: ElevatedButton(
                      onPressed: _isLoading
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              _handleLogin();
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'ENTRAR NA CAÇADA',
                                      style: GoogleFonts.cinzel(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const FaIcon(
                                  FontAwesomeIcons.arrowRightToBracket,
                                  size: 14,
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignUpCallout() {
    return GestureDetector(
      onTap: _isLoading
          ? null
          : () async {
              HapticFeedback.lightImpact();
              final created = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => SignUpScreen(
                    returnToCallerOnSuccess: widget.returnToCallerOnSuccess,
                  ),
                ),
              );
              if (created == true &&
                  widget.returnToCallerOnSuccess &&
                  mounted) {
                Navigator.of(context).pop(true);
              }
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF131D24),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.amareloVale.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.amareloVale.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: FaIcon(
                  FontAwesomeIcons.userPlus,
                  color: AppColors.amareloVale,
                  size: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Primeira vez no Enigma City?',
                    style: GoogleFonts.inter(
                      color: AppColors.cinzaMedio,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'CRIAR CONTA DE EXPLORADOR',
                    style: GoogleFonts.cinzel(
                      color: AppColors.amareloVale,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
            const FaIcon(
              FontAwesomeIcons.chevronRight,
              color: AppColors.amareloVale,
              size: 12,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label, FaIconData icon) {
    return Row(
      children: [
        FaIcon(icon, size: 12, color: AppColors.verdeVale),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required FaIconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onFieldSubmitted: onSubmitted,
      style: GoogleFonts.orbitron(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        fontSize: 14.5,
        letterSpacing: 0.8,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFF0A1218),
        hintText: hintText,
        hintStyle: GoogleFonts.orbitron(
          color: AppColors.cinzaMedio.withValues(alpha: 0.45),
          fontSize: 13.5,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(14.0),
          child: FaIcon(icon, color: AppColors.verdeVale, size: 16),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF1E3A45)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF1E3A45)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.verdeVale, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
    );
  }
}
