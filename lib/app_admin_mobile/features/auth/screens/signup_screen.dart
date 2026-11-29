import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/utils/identity_validators.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  int _currentStep = 0;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _cpfController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _phoneController = TextEditingController();

  final _formKeyStep1 = GlobalKey<FormState>();
  final _formKeyStep2 = GlobalKey<FormState>();

  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    _cpfController.dispose();
    _birthDateController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _onContinue() {
    if (_currentStep == 0) {
      if (_formKeyStep1.currentState!.validate()) {
        setState(() => _currentStep = 1);
      }
    } else {
      _submitForm();
    }
  }

  Future<void> _submitForm() async {
    if (!_formKeyStep2.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final authRepository = ref.read(authRepositoryProvider);
    final error = await authRepository.signUpWithEmailAndPassword(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
      fullName: _fullNameController.text.trim(),
      cpf: _cpfController.text.trim(),
      birthDate: _birthDateController.text.trim(),
      phone: _phoneController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error != null) {
      showStudioSnackBar(context, error, isError: true);
    } else {
      showStudioSnackBar(
        context,
        'Conta de Criador ativada com sucesso! Acesso isolado via e-mail e senha.',
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StudioScaffold(
      body: SafeArea(
        child: Column(
          children: [
            const StudioGlassHeader(
              title: 'CADASTRO DE CRIADOR',
              badgeLabel: 'NOVO PARCEIRO',
              badgeIcon: FontAwesomeIcons.userPlus,
              badgeColor: AppColors.verdeVale,
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStepIndicator(),
                    const SizedBox(height: 18),
                    StudioCard(
                      padding: const EdgeInsets.all(20),
                      child: _currentStep == 0
                          ? _buildStep1Form()
                          : _buildStep2Form(),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (_currentStep > 0) ...[
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: OutlinedButton.icon(
                                onPressed: _isLoading
                                    ? null
                                    : () => setState(() => _currentStep = 0),
                                icon: const FaIcon(
                                  FontAwesomeIcons.arrowLeft,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  'VOLTAR',
                                  style: GoogleFonts.cinzel(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: EnigmaStudioTokens.border,
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          flex: 2,
                          child: StudioPrimaryButton(
                            label: _currentStep == 0
                                ? 'AVANÇAR'
                                : 'CONCLUIR CADASTRO',
                            icon: _currentStep == 0
                                ? FontAwesomeIcons.arrowRight
                                : FontAwesomeIcons.check,
                            backgroundColor: _currentStep == 0
                                ? AppColors.verdeVale
                                : AppColors.amareloVale,
                            foregroundColor: _currentStep == 0
                                ? Colors.white
                                : Colors.black,
                            isLoading: _isLoading,
                            onPressed: _onContinue,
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
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      children: [
        Expanded(
          child: _StepPill(
            stepNumber: '01',
            label: 'ACESSO',
            active: _currentStep == 0,
            completed: _currentStep > 0,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StepPill(
            stepNumber: '02',
            label: 'IDENTIDADE',
            active: _currentStep == 1,
            completed: false,
          ),
        ),
      ],
    );
  }

  Widget _buildStep1Form() {
    return Form(
      key: _formKeyStep1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionTitle(
            title: 'Credenciais de Acesso',
            icon: FontAwesomeIcons.key,
          ),
          const SizedBox(height: 16),
          StudioTextField(
            controller: _emailController,
            label: 'E-mail',
            hint: 'seu@email.com',
            icon: FontAwesomeIcons.envelope,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Campo obrigatório';
              if (!v.contains('@')) return 'E-mail inválido';
              return null;
            },
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _passwordController,
            label: 'Senha',
            hint: 'Mínimo de 6 caracteres',
            icon: FontAwesomeIcons.lock,
            iconColor: AppColors.amareloVale,
            obscureText: true,
            validator: (v) =>
                (v == null || v.length < 6) ? 'Mínimo de 6 caracteres' : null,
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _confirmPasswordController,
            label: 'Confirmar Senha',
            hint: 'Repita sua senha',
            icon: FontAwesomeIcons.shieldHalved,
            iconColor: AppColors.amareloVale,
            obscureText: true,
            validator: (v) => v != _passwordController.text
                ? 'As senhas não coincidem'
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Form() {
    return Form(
      key: _formKeyStep2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionTitle(
            title: 'Dados do Criador',
            icon: FontAwesomeIcons.idCard,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.amareloVale.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.amareloVale.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              'Se você já possui conta de Explorador neste CPF, informe a mesma data de nascimento. Seu acesso de Criador permanecerá totalmente separado.',
              style: GoogleFonts.inter(
                color: const Color(0xFFD5E1E8),
                fontSize: 11.2,
                height: 1.38,
              ),
            ),
          ),
          const SizedBox(height: 16),
          StudioTextField(
            controller: _fullNameController,
            label: 'Nome Completo / Marca',
            hint: 'Como aparecerá nos eventos',
            icon: FontAwesomeIcons.user,
            textCapitalization: TextCapitalization.words,
            validator: (v) =>
                (v == null || v.trim().length < 3) ? 'Informe o nome completo' : null,
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _cpfController,
            label: 'CPF (Imutável após cadastro)',
            hint: '000.000.000-00',
            icon: FontAwesomeIcons.addressCard,
            useOrbitron: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              CpfTextInputFormatter(),
            ],
            validator: IdentityValidators.validateCpfField,
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _birthDateController,
            label: 'Data de Nascimento (Imutável)',
            hint: 'DD/MM/AAAA',
            icon: FontAwesomeIcons.cakeCandles,
            useOrbitron: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              BirthDateTextInputFormatter(),
            ],
            validator: IdentityValidators.validateBirthDateField,
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _phoneController,
            label: 'WhatsApp / Telefone',
            hint: '(00) 00000-0000',
            icon: FontAwesomeIcons.phone,
            useOrbitron: true,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              PhoneTextInputFormatter(),
            ],
            validator: IdentityValidators.validatePhoneField,
          ),
        ],
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  final String stepNumber;
  final String label;
  final bool active;
  final bool completed;

  const _StepPill({
    required this.stepNumber,
    required this.label,
    required this.active,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    final color = active
        ? AppColors.amareloVale
        : (completed ? AppColors.verdeVale : EnigmaStudioTokens.mutedText);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: EnigmaStudioTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active || completed
              ? color.withValues(alpha: 0.6)
              : EnigmaStudioTokens.border,
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            stepNumber,
            style: GoogleFonts.orbitron(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.cinzel(
              color: active || completed ? Colors.white : color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
