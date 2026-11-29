import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:oenigma/app_cliente/features/auth/providers/auth_provider.dart';
import 'package:oenigma/core/models/user_wallet_model.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? playerData;
  final UserWalletModel? walletData;

  const ProfileScreen({
    super.key,
    this.playerData,
    this.walletData,
  });

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isUploadingPhoto = false;

  String _formatMaskedCpf(String? cpf) {
    if (cpf == null || cpf.trim().isEmpty) return 'Não cadastrado';
    final digits = cpf.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11) {
      return '***.${digits.substring(3, 6)}.${digits.substring(6, 9)}-**';
    }
    return cpf;
  }

  String _formatPhone(String? phone) {
    if (phone == null || phone.trim().isEmpty) return 'Não informado';
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11) {
      return '(${digits.substring(0, 2)}) ${digits.substring(2, 7)}-${digits.substring(7)}';
    } else if (digits.length == 10) {
      return '(${digits.substring(0, 2)}) ${digits.substring(2, 6)}-${digits.substring(6)}';
    }
    return phone;
  }

  Future<void> _updateProfilePhoto(ParseUser user) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);

    if (pickedFile != null) {
      setState(() => _isUploadingPhoto = true);
      try {
        final bytes = await pickedFile.readAsBytes();
        ParseFileBase parseFile;

        if (kIsWeb) {
          parseFile = ParseWebFile(bytes, name: 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
        } else {
          parseFile = ParseFile(File(pickedFile.path));
        }

        final response = await parseFile.save();

        if (response.success && parseFile.url != null) {
          user.set('photoURL', parseFile.url);
          await user.save();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Row(
                  children: [
                    FaIcon(FontAwesomeIcons.circleCheck, color: Colors.white, size: 16),
                    SizedBox(width: 10),
                    Text('Foto de perfil atualizada com sucesso!'),
                  ],
                ),
                backgroundColor: AppColors.verdeVale,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            );
          }
        } else {
          throw Exception(response.error?.message ?? 'Falha ao salvar imagem no servidor');
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao atualizar foto: $e'),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isUploadingPhoto = false);
        }
      }
    }
  }

  void _showEditProfileModal(ParseUser user) {
    final nameController = TextEditingController(text: user.get<String>('name') ?? '');
    final phoneController = TextEditingController(text: user.get<String>('phone') ?? '');
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                top: 24,
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 28,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF131D24),
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                border: Border(
                  top: BorderSide(color: Color(0xFF1E3A45), width: 1.5),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Puxador central
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Cabeçalho do modal
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.verdeVale.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const FaIcon(FontAwesomeIcons.userPen, color: AppColors.verdeVale, size: 16),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                'EDITAR PERFIL',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cinzel(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isSaving)
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.cinzaMedio, size: 22),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Campo: Nome Completo
                  Text(
                    'NOME COMPLETO',
                    style: GoogleFonts.cinzel(
                      color: AppColors.cinzaMedio,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildInputField(
                    controller: nameController,
                    hint: 'Seu nome completo',
                    icon: FontAwesomeIcons.user,
                    enabled: !isSaving,
                  ),
                  const SizedBox(height: 16),

                  // Campo: Telefone
                  Text(
                    'TELEFONE / WHATSAPP',
                    style: GoogleFonts.cinzel(
                      color: AppColors.cinzaMedio,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildInputField(
                    controller: phoneController,
                    hint: '(00) 00000-0000',
                    icon: FontAwesomeIcons.phone,
                    enabled: !isSaving,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B1115),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF1E3A45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.lock,
                          color: AppColors.amareloVale,
                          size: 12,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'CPF e Data de Nascimento são bloqueados após o cadastro por segurança.',
                            style: GoogleFonts.inter(
                              color: AppColors.cinzaMedio,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Botão: Salvar Dados
                  Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: AppColors.gradienteVerdeVale,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.verdeVale.withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              setModalState(() => isSaving = true);
                              HapticFeedback.lightImpact();

                              user.set('name', nameController.text.trim());
                              user.set('phone', phoneController.text.trim());

                              final response = await user.save();
                              setModalState(() => isSaving = false);

                              if (response.success) {
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: const Row(
                                        children: [
                                          FaIcon(FontAwesomeIcons.circleCheck, color: Colors.white, size: 16),
                                          SizedBox(width: 10),
                                          Text('Perfil atualizado com sucesso!'),
                                        ],
                                      ),
                                      backgroundColor: AppColors.verdeVale,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                  );
                                  setState(() {});
                                }
                              } else {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Erro: ${response.error?.message}'),
                                      backgroundColor: AppColors.danger,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                      ),
                      child: isSaving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                            )
                          : Text(
                              'SALVAR ALTERAÇÕES',
                              style: GoogleFonts.cinzel(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                letterSpacing: 0.8,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required FaIconData icon,
    required bool enabled,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        hintText: hint,
        hintStyle: GoogleFonts.inter(color: AppColors.cinzaMedio, fontSize: 13),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(13.0),
          child: FaIcon(icon, color: AppColors.verdeVale, size: 15),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.verdeVale, width: 1.5),
        ),
      ),
    );
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF131D24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF1E3A45), width: 1.5),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const FaIcon(
                FontAwesomeIcons.arrowRightFromBracket,
                color: AppColors.danger,
                size: 15,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Sair da Conta',
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          'Deseja realmente desconectar? Suas conquistas, saldos e progresso em enigmas ficam salvos com segurança na sua conta.',
          style: GoogleFonts.inter(
            color: const Color(0xFF91A3AE),
            fontSize: 13,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'CANCELAR',
              style: GoogleFonts.cinzel(
                color: AppColors.cinzaMedio,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              HapticFeedback.lightImpact();
              await ref.read(authRepositoryProvider).signOut();
            },
            child: Text(
              'CONFIRMAR SAÍDA',
              style: GoogleFonts.cinzel(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0B1115),
      body: Stack(
        children: [
          // Luzes ambientais suaves (Padrão Enigma)
          Positioned(
            top: -50,
            right: -50,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.verdeVale.withValues(alpha: 0.10),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -50,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.amareloVale.withValues(alpha: 0.08),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Bar elegante e integrada Enigma Style
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Navigator.canPop(context)
                          ? GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                Navigator.of(context).pop();
                              },
                              child: Container(
                                width: 38,
                                height: 38,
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
                          : const SizedBox(width: 38),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.verdeVale.withValues(alpha: 0.15),
                              border: Border.all(
                                color: AppColors.verdeVale.withValues(alpha: 0.4),
                                width: 1,
                              ),
                            ),
                            child: const FaIcon(
                              FontAwesomeIcons.idBadge,
                              color: AppColors.verdeVale,
                              size: 12,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'PERFIL DO CAÇADOR',
                            style: GoogleFonts.cinzel(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 38),
                    ],
                  ),
                ),

            Expanded(
              child: authState.when(
                data: (user) {
                  if (user == null) {
                    return Center(
                      child: Text(
                        'Sessão expirada. Faça login novamente.',
                        style: GoogleFonts.inter(color: AppColors.cinzaMedio),
                      ),
                    );
                  }

                  final name = user.get<String>('name') ?? (user.get<String>('username') ?? 'Explorador');
                  final email = user.get<String>('email') ?? 'Não cadastrado';
                  final phone = user.get<String>('phone') ?? '';
                  final cpf = user.get<String>('cpf') ?? '';
                  final birthDate = user.get<String>('birthDate') ?? '';
                  final xp = user.get<num>('xp')?.toInt() ?? 0;
                  final league = (user.get<String>('league') ?? 'Bronze').toUpperCase();
                  final photoUrl = user.get<String>('photoURL');

                  final double balance = (user.get<num>('balance'))?.toDouble() ??
                      (widget.walletData?.balance ?? 0.0);

                  final int eventosJogados = user.get<Map<String, dynamic>>('events')?.keys.length ??
                      (widget.playerData?['events'] is Map ? (widget.playerData!['events'] as Map).keys.length : 0);

                  final int eventosVencidos = user.get<List<dynamic>>('winnerEvents')?.length ??
                      (widget.playerData?['winnerEvents'] is List ? (widget.playerData!['winnerEvents'] as List).length : 0);

                  return RefreshIndicator(
                    color: AppColors.verdeVale,
                    backgroundColor: const Color(0xFF131D24),
                    onRefresh: () async {
                      await user.fetch();
                      if (mounted) setState(() {});
                    },
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 8.0),
                      child: Column(
                        children: [
                          // 1. Hero Card do Caçador com Foto, Nível e Barra de XP
                          _buildHunterHeroCard(user, name, league, xp, photoUrl),
                          const SizedBox(height: 18),

                          // 2. HUD Grid de Estatísticas (Saldo, Caçadas, Vitórias, Patente)
                          _buildHunterMetricsGrid(balance, eventosJogados, eventosVencidos, xp),
                          const SizedBox(height: 18),

                          // 2.5 Conquistas & Medalhas Desbloqueáveis (Com explicação ao tocar)
                          _buildAchievementsGrid(
                            xp: xp,
                            eventosJogados: eventosJogados,
                            eventosVencidos: eventosVencidos,
                          ),
                          const SizedBox(height: 18),

                          // 3. Card de Indicação & Convite de Amigos (Viral Loop Gamificado)
                          _buildReferralCard(user),
                          const SizedBox(height: 18),

                          // 4. Card de Dados Cadastrais & Segurança (Zero Trust)
                          _buildAccountSecurityCard(cpf, birthDate, email, phone),
                          const SizedBox(height: 18),

                          // 4. Configurações de Imersão e Áudio
                          _buildAudioSettingsCard(),
                          const SizedBox(height: 22),

                          // 5. Botões de Ação
                          _buildActionButtons(context, ref, user),
                          const SizedBox(height: 36),
                        ],
                      ),
                    ),
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.verdeVale),
                ),
                error: (err, stack) => Center(
                  child: Text('Erro: $err', style: const TextStyle(color: AppColors.danger)),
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

  // =========================================================================
  // 1. HERO CARD DO CAÇADOR (Crachá do Aventureiro com Anel de Nível & XP)
  // =========================================================================
  Widget _buildHunterHeroCard(
    ParseUser user,
    String name,
    String league,
    int xp,
    String? photoUrl,
  ) {
    final int level = (xp / 500).floor() + 1;
    final int currentLevelProgressXp = xp % 500;
    final double levelProgressFraction = (currentLevelProgressXp / 500.0).clamp(0.05, 1.0);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Efeito de iluminação sutil no canto superior
          Positioned(
            top: -20,
            right: -20,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.verdeVale.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            child: Column(
              children: [
                // Avatar com Anel Metálico + Botão de Câmera Sobreposto
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Anel gradiente esmeralda / ouro
                      Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [AppColors.amareloVale, AppColors.verdeVale],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.verdeVale.withValues(alpha: 0.35),
                              blurRadius: 18,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(3.5),
                          child: ClipOval(
                            child: Container(
                              color: const Color(0xFF0C171F),
                              child: _isUploadingPhoto
                                  ? const Center(
                                      child: SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          color: AppColors.verdeVale,
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                    )
                                  : (photoUrl != null && photoUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: photoUrl,
                                          fit: BoxFit.cover,
                                          width: 96,
                                          height: 96,
                                          placeholder: (context, url) => const Center(
                                            child: SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(color: AppColors.verdeVale, strokeWidth: 2),
                                            ),
                                          ),
                                          errorWidget: (context, url, error) => const Center(
                                            child: FaIcon(FontAwesomeIcons.solidUser, size: 38, color: AppColors.verdeVale),
                                          ),
                                        )
                                      : const Center(
                                          child: FaIcon(FontAwesomeIcons.solidUser, size: 40, color: AppColors.verdeVale),
                                        )),
                            ),
                          ),
                        ),
                      ),

                      // Botão Flutuante de Câmera para troca imediata de foto
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _isUploadingPhoto ? null : () => _updateProfilePhoto(user),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.amareloVale,
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF131D24), width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: FaIcon(FontAwesomeIcons.camera, color: Color(0xFF131D24), size: 13),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Nome do Caçador
                Text(
                  name,
                  style: GoogleFonts.cinzel(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),

                // Badge da Liga & Patente
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C242C),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF00A4B4).withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FaIcon(FontAwesomeIcons.crown, color: Color(0xFF00A4B4), size: 11),
                          const SizedBox(width: 6),
                          Text(
                            'LIGA $league',
                            style: GoogleFonts.cinzel(
                              color: const Color(0xFF00A4B4),
                              fontWeight: FontWeight.w900,
                              fontSize: 10.5,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF261D0C),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.amareloVale.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FaIcon(FontAwesomeIcons.bolt, color: AppColors.amareloVale, size: 11),
                          const SizedBox(width: 6),
                          Text(
                            'NÍVEL $level',
                            style: GoogleFonts.cinzel(
                              color: AppColors.amareloVale,
                              fontWeight: FontWeight.w900,
                              fontSize: 10.5,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Barra de Progresso de XP
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'PROGRESSO DO NÍVEL',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cinzel(
                              color: AppColors.cinzaMedio,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$currentLevelProgressXp / 500 XP',
                          style: GoogleFonts.orbitron(
                            color: const Color(0xFFCFD8DC),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Container(
                      height: 8,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C171F),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF1E3A45),
                          width: 1,
                        ),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: levelProgressFraction,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00A4B4), AppColors.amareloVale],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00A4B4).withValues(alpha: 0.5),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 2.5 GRADE DE CONQUISTAS & MEDALHAS (EXPLICA O QUE FALTA PARA DESBLOQUEAR)
  // =========================================================================
  Widget _buildAchievementsGrid({
    required int xp,
    required int eventosJogados,
    required int eventosVencidos,
  }) {
    final badges = <({
      String title,
      String rule,
      FaIconData icon,
      bool unlocked,
      Color accent,
    })>[
      (
        title: '1ª Caçada',
        rule: 'Entre em 1 expedição (atual: $eventosJogados/1).',
        icon: FontAwesomeIcons.compass,
        unlocked: eventosJogados >= 1,
        accent: AppColors.verdeVale,
      ),
      (
        title: 'Explorador',
        rule: 'Participe de 3 eventos (atual: $eventosJogados/3).',
        icon: FontAwesomeIcons.mapLocationDot,
        unlocked: eventosJogados >= 3,
        accent: AppColors.verdeVale,
      ),
      (
        title: 'Liga Prata',
        rule: 'Alcance 501 XP jogando enigmas (atual: $xp/501 XP).',
        icon: FontAwesomeIcons.medal,
        unlocked: xp >= 501,
        accent: const Color(0xFF00A4B4),
      ),
      (
        title: 'Liga Ouro',
        rule: 'Alcance 1.501 XP em desafios (atual: $xp/1501 XP).',
        icon: FontAwesomeIcons.award,
        unlocked: xp >= 1501,
        accent: AppColors.amareloVale,
      ),
      (
        title: '1º Lugar',
        rule: 'Vença 1 evento em 1º lugar (atual: $eventosVencidos/1).',
        icon: FontAwesomeIcons.trophy,
        unlocked: eventosVencidos >= 1,
        accent: AppColors.amareloVale,
      ),
      (
        title: 'Lenda Vale',
        rule: 'Alcance 6.001 XP acumulados (atual: $xp/6001 XP).',
        icon: FontAwesomeIcons.crown,
        unlocked: xp >= 6001,
        accent: AppColors.amareloVale,
      ),
    ];

    final unlockedCount = badges.where((b) => b.unlocked).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FaIcon(
                    FontAwesomeIcons.trophy,
                    color: AppColors.amareloVale,
                    size: 13,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CONQUISTAS',
                    style: GoogleFonts.cinzel(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$unlockedCount/${badges.length} • Toque para ver regra',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: AppColors.cinzaMedio,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            itemCount: badges.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, idx) {
              final b = badges[idx];
              return GestureDetector(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        b.unlocked
                            ? '✓ Conquista "${b.title}" desbloqueada! (${b.rule})'
                            : 'Para desbloquear "${b.title}": ${b.rule}',
                      ),
                      backgroundColor:
                          b.unlocked ? AppColors.verdeVale : const Color(0xFF1E3A45),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: b.unlocked
                        ? b.accent.withValues(alpha: 0.14)
                        : const Color(0xFF0F171B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: b.unlocked
                          ? b.accent.withValues(alpha: 0.6)
                          : Colors.white.withValues(alpha: 0.08),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          FaIcon(
                            b.icon,
                            size: 20,
                            color: b.unlocked ? b.accent : Colors.white24,
                          ),
                          if (!b.unlocked)
                            const Positioned(
                              right: -6,
                              bottom: -4,
                              child: FaIcon(
                                FontAwesomeIcons.lock,
                                size: 9,
                                color: AppColors.cinzaMedio,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        b.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          color: b.unlocked ? Colors.white : AppColors.cinzaMedio,
                          fontSize: 10.5,
                          fontWeight:
                              b.unlocked ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 2. GRID DE ESTATÍSTICAS (HUD DE EXPLORADOR)
  // =========================================================================
  Widget _buildHunterMetricsGrid(double balance, int jogados, int vencidos, int xp) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'SALDO ATUAL',
                value: 'R\$ ${balance.toStringAsFixed(2).replaceAll('.', ',')}',
                icon: FontAwesomeIcons.coins,
                accentColor: const Color(0xFFF3A522),
                bgTint: const Color(0xFFF3A522).withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                title: 'EXPEDIÇÕES',
                value: jogados.toString(),
                icon: FontAwesomeIcons.mapLocationDot,
                accentColor: const Color(0xFF00A4B4),
                bgTint: const Color(0xFF00A4B4).withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'VITÓRIAS',
                value: vencidos.toString(),
                icon: FontAwesomeIcons.trophy,
                accentColor: const Color(0xFFFFB300),
                bgTint: const Color(0xFFFFB300).withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                title: 'EXPERIÊNCIA',
                value: '$xp XP',
                icon: FontAwesomeIcons.medal,
                accentColor: const Color(0xFF4CAF50),
                bgTint: const Color(0xFF4CAF50).withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required FaIconData icon,
    required Color accentColor,
    required Color bgTint,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7.5),
                decoration: BoxDecoration(
                  color: bgTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withValues(alpha: 0.35), width: 1),
                ),
                child: FaIcon(icon, color: accentColor, size: 14),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cinzel(
                    color: const Color(0xFF91A3AE),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.orbitron(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // CARD DE INDICAÇÃO & CONVITE (VIRAL LOOP GAMIFICADO)
  // =========================================================================
  Widget _buildReferralCard(ParseUser user) {
    final inviteCode = 'ENIGMA-${user.objectId?.substring(0, 6).toUpperCase() ?? "EXPLORER"}';
    final hasReferredBy = user.get('referredBy') != null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.amareloVale.withValues(alpha: 0.4), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.amareloVale.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.amareloVale.withValues(alpha: 0.5)),
                      ),
                      child: const FaIcon(FontAwesomeIcons.gift, color: AppColors.amareloVale, size: 15),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'CONVIDE & GANHE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cinzel(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: BoxDecoration(
                  color: AppColors.amareloVale.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.amareloVale.withValues(alpha: 0.5), width: 1),
                ),
                child: Text(
                  '+R\$ 2,00 CADA',
                  style: GoogleFonts.orbitron(
                    color: AppColors.amareloVale,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Compartilhe seu código com amigos. Quando eles entrarem no app, vocês dois ganham R\$ 2,00 de saldo e +50 XP de honra!',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.85),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),

          // Caixa do Código com botão de cópia
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0C171F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1E3A45), width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SEU CÓDIGO EXCLUSIVO',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          fontSize: 8.5,
                          color: const Color(0xFF91A3AE),
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        inviteCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.amareloVale,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Clipboard.setData(ClipboardData(text: inviteCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Código copiado para a área de transferência!'),
                        backgroundColor: AppColors.verdeVale,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const FaIcon(FontAwesomeIcons.copy, size: 12, color: Colors.black),
                  label: Text(
                    'COPIAR',
                    style: GoogleFonts.cinzel(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.amareloVale,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Botões: Compartilhar no WhatsApp / Inserir Código de Amigo
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    final text = '🏆 Venha caçar tesouros reais comigo no app O Enigma! Use meu código $inviteCode e ganhe R\$ 2,00 de saldo inicial: https://dnstecnologia.github.io/oenigma';
                    SharePlus.instance.share(ShareParams(text: text));
                  },
                  icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 14, color: Colors.white),
                  label: Text(
                    'CONVIDAR AMIGOS',
                    style: GoogleFonts.cinzel(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              if (!hasReferredBy) ...[
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () => _openEnterReferralSheet(user),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.verdeVale),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    'USAR CÓDIGO',
                    style: GoogleFonts.cinzel(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.verdeVale,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _openEnterReferralSheet(ParseUser user) {
    final messenger = ScaffoldMessenger.of(context);
    final controller = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF131D24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (_, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 22,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 22,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'INSERIR CÓDIGO DE AMIGO',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cinzel(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.amareloVale,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Digite o código fornecido pelo seu amigo (ex: ENIGMA-123ABC) para resgatar R\$ 2,00 de saldo e +50 XP imediatamente.',
                    style: GoogleFonts.inter(fontSize: 12.5, color: Colors.white70, height: 1.35),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    textCapitalization: TextCapitalization.characters,
                    style: GoogleFonts.orbitron(
                      color: AppColors.amareloVale,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 1.5,
                    ),
                    decoration: InputDecoration(
                      hintText: 'ENIGMA-XXXXXX',
                      hintStyle: GoogleFonts.orbitron(color: Colors.white24, fontSize: 14),
                      filled: true,
                      fillColor: const Color(0xFF0C171F),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFF1E3A45)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFF1E3A45)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.amareloVale),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final code = controller.text.trim();
                            if (code.isEmpty) return;
                            setSheetState(() => isSubmitting = true);
                            try {
                              final func = ParseCloudFunction('applyReferralCode');
                              final res = await func.execute(parameters: {'referralCode': code});
                              if (res.success && res.result != null) {
                                final data = Map<String, dynamic>.from(res.result as Map);
                                if (data['success'] == true) {
                                  await user.fetch();
                                  if (mounted) setState(() {});
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(data['message'] ?? 'Bônus resgatado com sucesso!'),
                                      backgroundColor: AppColors.verdeVale,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                              }
                              final err = res.error?.message ?? 'Código inválido.';
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(err),
                                  backgroundColor: AppColors.danger,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } catch (e) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Erro: $e'),
                                  backgroundColor: AppColors.danger,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } finally {
                              if (ctx.mounted) setSheetState(() => isSubmitting = false);
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.amareloVale,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                          )
                        : Text(
                            'RESGATAR BÔNUS DE R\$ 2,00',
                            style: GoogleFonts.cinzel(
                              color: Colors.black,
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                              letterSpacing: 0.8,
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // =========================================================================
  // 3. CARTÃO DE DADOS CADASTRAIS & SEGURANÇA (ZERO TRUST)
  // =========================================================================
  Widget _buildAccountSecurityCard(String cpf, String birthDate, String email, String phone) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7.5),
                      decoration: BoxDecoration(
                        color: AppColors.verdeVale.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const FaIcon(FontAwesomeIcons.shieldHalved, color: AppColors.verdeVale, size: 13),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'DADOS & SEGURANÇA',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F3123),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF2E7D32).withValues(alpha: 0.6), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified, color: Color(0xFF4CAF50), size: 12),
                    const SizedBox(width: 4),
                    Text(
                      'ATIVO',
                      style: GoogleFonts.cinzel(
                        color: const Color(0xFF4CAF50),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // CPF Mascarado
          _buildInfoRow(
            icon: FontAwesomeIcons.fingerprint,
            label: 'CPF DE ACESSO & PIX',
            value: _formatMaskedCpf(cpf),
            trailingBadge: 'IMUTÁVEL',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: const Color(0xFF1E3A45).withValues(alpha: 0.6), height: 1),
          ),

          // Data de Nascimento
          _buildInfoRow(
            icon: FontAwesomeIcons.cakeCandles,
            label: 'DATA DE NASCIMENTO',
            value: birthDate.trim().isNotEmpty ? birthDate.trim() : 'Não cadastrada',
            trailingBadge: 'IMUTÁVEL',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: const Color(0xFF1E3A45).withValues(alpha: 0.6), height: 1),
          ),

          // E-mail
          _buildInfoRow(
            icon: FontAwesomeIcons.envelope,
            label: 'IDENTIFICADOR DE CONTA',
            value: email,
            canCopy: true,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: const Color(0xFF1E3A45).withValues(alpha: 0.6), height: 1),
          ),

          // Telefone
          _buildInfoRow(
            icon: FontAwesomeIcons.phone,
            label: 'TELEFONE',
            value: _formatPhone(phone),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required FaIconData icon,
    required String label,
    required String value,
    String? trailingBadge,
    bool canCopy = false,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF0C171F),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF1E3A45), width: 1),
          ),
          child: Center(
            child: FaIcon(icon, color: const Color(0xFF00A4B4), size: 13.5),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.cinzel(
                  color: const Color(0xFF91A3AE),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (trailingBadge != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              trailingBadge,
              style: GoogleFonts.cinzel(
                color: const Color(0xFF91A3AE),
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        if (canCopy && value.isNotEmpty && value != 'Não cadastrado')
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Copiado para a área de transferência!'),
                  backgroundColor: AppColors.verdeVale,
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const FaIcon(FontAwesomeIcons.copy, color: AppColors.cinzaMedio, size: 12),
            ),
          ),
      ],
    );
  }

  // =========================================================================
  // 4. CONFIGURAÇÕES DE ÁUDIO & IMERSÃO
  // =========================================================================
  Widget _buildAudioSettingsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.verdeVale.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.verdeVale.withValues(alpha: 0.35), width: 1),
                  ),
                  child: Center(
                    child: FaIcon(
                      SoundService.isMuted ? FontAwesomeIcons.volumeXmark : FontAwesomeIcons.volumeHigh,
                      color: AppColors.verdeVale,
                      size: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SOM DA RELÍQUIA',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        SoundService.isMuted
                            ? 'Efeito sonoro silenciado'
                            : 'Toca ao encontrar uma relíquia',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: const Color(0xFF91A3AE),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: !SoundService.isMuted,
            activeTrackColor: AppColors.verdeVale.withValues(alpha: 0.6),
            activeThumbColor: AppColors.verdeVale,
            onChanged: (enabled) {
              HapticFeedback.lightImpact();
              setState(() {
                SoundService.toggleMute();
              });
            },
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 5. BOTÕES DE AÇÃO (EDITAR PERFIL E SAIR DA CONTA)
  // =========================================================================
  Widget _buildActionButtons(BuildContext context, WidgetRef ref, ParseUser user) {
    return Column(
      children: [
        // Botão Primário: Editar Perfil
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            _showEditProfileModal(user);
          },
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              gradient: AppColors.gradienteVerdeVale,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppColors.verdeVale.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FaIcon(FontAwesomeIcons.penToSquare, size: 14, color: Colors.white),
                const SizedBox(width: 9),
                Text(
                  'EDITAR DADOS PESSOAIS',
                  style: GoogleFonts.cinzel(
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    fontSize: 12.5,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Botão Secundário: Sair da Conta
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            _confirmSignOut(context, ref);
          },
          child: Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FaIcon(FontAwesomeIcons.arrowRightFromBracket, size: 13, color: AppColors.danger),
                const SizedBox(width: 8),
                Text(
                  'SAIR DA CONTA',
                  style: GoogleFonts.cinzel(
                    fontWeight: FontWeight.w800,
                    color: AppColors.danger,
                    fontSize: 12,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
