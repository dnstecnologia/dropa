import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_cliente/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_cliente/features/home/providers/deep_link_provider.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/utils/identity_validators.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  final bool returnToCallerOnSuccess;

  const SignUpScreen({super.key, this.returnToCallerOnSuccess = false});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _fullNameController = TextEditingController();
  final _cpfController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _phoneController = TextEditingController();
  final _referralController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _showReferralField = false;
  String? _capturedReferralCode;

  @override
  void initState() {
    super.initState();
    final initialRef =
        extractDeepLinkReferralCode(Uri.base) ??
        ref.read(deepLinkReferralCodeProvider);
    if (initialRef != null) {
      _capturedReferralCode = initialRef;
      _referralController.text = initialRef;
    } else {
      _loadPendingReferral();
    }
  }

  Future<void> _loadPendingReferral() async {
    final pending = await readPendingReferralCode();
    if (!mounted || pending == null) return;
    if (_referralController.text.trim().isEmpty) {
      setState(() {
        _capturedReferralCode = pending;
        _referralController.text = pending;
      });
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _cpfController.dispose();
    _birthDateController.dispose();
    _phoneController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final referralCandidate = _referralController.text.trim().isNotEmpty
        ? _referralController.text.trim()
        : _capturedReferralCode;

    final authRepository = ref.read(authRepositoryProvider);
    final error = await authRepository.signUpPlayer(
      fullName: _fullNameController.text.trim(),
      cpf: _cpfController.text,
      birthDate: _birthDateController.text.trim(),
      phone: _phoneController.text.trim(),
      referralCode: referralCandidate,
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
                            color: AppColors.amareloVale.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          'PASSAPORTE ÚNICO',
                          style: GoogleFonts.cinzel(
                            color: AppColors.amareloVale,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 20),
                            _buildSignUpForm(),
                            const SizedBox(height: 24),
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
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF0A161B),
            boxShadow: [
              BoxShadow(
                color: AppColors.verdeVale.withValues(alpha: 0.28),
                blurRadius: 20,
                spreadRadius: 2,
              ),
              BoxShadow(
                color: AppColors.amareloVale.withValues(alpha: 0.14),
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
        const SizedBox(height: 12),
        Text(
          'NOVO EXPLORADOR',
          style: GoogleFonts.cinzel(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Cadastro rápido e protegido em uma única etapa.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            color: AppColors.cinzaMedio,
          ),
        ),
      ],
    );
  }

  Widget _buildSignUpForm() {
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
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Aviso de imutabilidade e chave Pix CPF
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amareloVale.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.amareloVale.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: FaIcon(
                            FontAwesomeIcons.lock,
                            color: AppColors.amareloVale,
                            size: 13,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'CPF e Data de Nascimento são permanentes após a criação, validam seu login sem senha e definem a chave Pix CPF dos seus saques.',
                            style: GoogleFonts.inter(
                              color: const Color(0xFFDDE6EB),
                              fontSize: 11.2,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  _buildSectionTitle('IDENTIDADE IMUTÁVEL'),
                  const SizedBox(height: 12),

                  _buildFieldLabel('CPF', FontAwesomeIcons.fingerprint),
                  const SizedBox(height: 6),
                  _buildTextFormField(
                    controller: _cpfController,
                    hintText: '000.000.000-00',
                    icon: FontAwesomeIcons.idCard,
                    keyboardType: TextInputType.number,
                    useOrbitron: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      CpfTextInputFormatter(),
                    ],
                    validator: IdentityValidators.validateCpfField,
                  ),
                  const SizedBox(height: 14),

                  _buildFieldLabel(
                    'DATA DE NASCIMENTO',
                    FontAwesomeIcons.calendarDay,
                  ),
                  const SizedBox(height: 6),
                  _buildTextFormField(
                    controller: _birthDateController,
                    hintText: 'DD/MM/AAAA',
                    icon: FontAwesomeIcons.cakeCandles,
                    keyboardType: TextInputType.number,
                    useOrbitron: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      BirthDateTextInputFormatter(),
                    ],
                    validator: IdentityValidators.validateBirthDateField,
                  ),

                  const SizedBox(height: 22),
                  _buildSectionTitle('PERFIL DO EXPLORADOR'),
                  const SizedBox(height: 12),

                  _buildFieldLabel('NOME COMPLETO', FontAwesomeIcons.solidUser),
                  const SizedBox(height: 6),
                  _buildTextFormField(
                    controller: _fullNameController,
                    hintText: 'Seu nome completo',
                    icon: FontAwesomeIcons.userTag,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Informe seu nome completo'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  _buildFieldLabel(
                    'CELULAR / WHATSAPP',
                    FontAwesomeIcons.phone,
                  ),
                  const SizedBox(height: 6),
                  _buildTextFormField(
                    controller: _phoneController,
                    hintText: '(11) 99999-9999',
                    icon: FontAwesomeIcons.mobileScreen,
                    keyboardType: TextInputType.phone,
                    useOrbitron: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      PhoneTextInputFormatter(),
                    ],
                    validator: IdentityValidators.validatePhoneField,
                  ),
                  const SizedBox(height: 16),

                  if (_capturedReferralCode != null && !_showReferralField)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.verdeVale.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.verdeVale.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.gift,
                            color: AppColors.amareloVale,
                            size: 14,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Convite $_capturedReferralCode ativo (+R\$ 2,00 de bônus)',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _showReferralField = true),
                            child: Text(
                              'Alterar',
                              style: GoogleFonts.inter(
                                color: AppColors.amareloVale,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_showReferralField) ...[
                    _buildFieldLabel(
                      'CÓDIGO DE INDICAÇÃO (OPCIONAL)',
                      FontAwesomeIcons.gift,
                    ),
                    const SizedBox(height: 6),
                    _buildTextFormField(
                      controller: _referralController,
                      hintText: 'ENIGMA-XXXXXX',
                      icon: FontAwesomeIcons.ticket,
                      useOrbitron: true,
                      textCapitalization: TextCapitalization.characters,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        if (normalizeReferralCode(v) == null) {
                          return 'Código inválido (ex: ENIGMA-123ABC)';
                        }
                        return null;
                      },
                    ),
                  ] else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () => setState(() => _showReferralField = true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const FaIcon(
                                FontAwesomeIcons.gift,
                                size: 12,
                                color: AppColors.amareloVale,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  'Tem um código de indicação? (+R\$ 2,00)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: AppColors.amareloVale,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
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
                              _submitForm();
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
                                      'ATIVAR CONTA',
                                      style: GoogleFonts.cinzel(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const FaIcon(FontAwesomeIcons.check, size: 14),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      Text(
                        'Já possui cadastro?',
                        style: GoogleFonts.inter(
                          color: AppColors.cinzaMedio,
                          fontSize: 12.5,
                        ),
                      ),
                      GestureDetector(
                        onTap: _isLoading
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                Navigator.of(context).pop();
                              },
                        child: Text(
                          'Fazer Login',
                          style: GoogleFonts.inter(
                            color: AppColors.verdeVale,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Text(
          title,
          style: GoogleFonts.cinzel(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppColors.amareloVale,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(height: 1, color: const Color(0xFF1E3A45)),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label, FaIconData icon) {
    return Row(
      children: [
        FaIcon(icon, size: 11.5, color: AppColors.verdeVale),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String hintText,
    required FaIconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool useOrbitron = false,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      style: useOrbitron
          ? GoogleFonts.orbitron(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              letterSpacing: 0.6,
            )
          : GoogleFonts.inter(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFF0A1218),
        hintText: hintText,
        hintStyle: (useOrbitron ? GoogleFonts.orbitron() : GoogleFonts.inter())
            .copyWith(
              color: AppColors.cinzaMedio.withValues(alpha: 0.45),
              fontSize: 13,
            ),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(14.0),
          child: FaIcon(icon, color: AppColors.verdeVale, size: 15),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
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
