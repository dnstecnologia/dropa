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
import 'package:oenigma/core/utils/app_links.dart';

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
                            'PERFIL',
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
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
                      child: Column(
                        children: [
                          _buildHunterHeroCard(user, name, league, xp, photoUrl),
                          const SizedBox(height: 12),
                          _buildHunterMetricsGrid(balance, eventosJogados, eventosVencidos, xp),
                          const SizedBox(height: 12),
                          _buildReferralCard(user),
                          const SizedBox(height: 12),
                          _buildAccountSecurityCard(user, cpf, birthDate, phone),
                          const SizedBox(height: 16),
                          _buildActionButtons(context, ref, user),
                          const SizedBox(height: 28),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [AppColors.amareloVale, AppColors.verdeVale],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(2.5),
                      child: ClipOval(
                        child: Container(
                          color: const Color(0xFF0C171F),
                          child: _isUploadingPhoto
                              ? const Center(
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: AppColors.verdeVale,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : (photoUrl != null && photoUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: photoUrl,
                                      fit: BoxFit.cover,
                                      width: 64,
                                      height: 64,
                                      errorWidget: (_, _, _) => const Center(
                                        child: FaIcon(
                                          FontAwesomeIcons.solidUser,
                                          size: 26,
                                          color: AppColors.verdeVale,
                                        ),
                                      ),
                                    )
                                  : const Center(
                                      child: FaIcon(
                                        FontAwesomeIcons.solidUser,
                                        size: 26,
                                        color: AppColors.verdeVale,
                                      ),
                                    )),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: GestureDetector(
                      onTap: _isUploadingPhoto ? null : () => _updateProfilePhoto(user),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: AppColors.amareloVale,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF131D24), width: 2),
                        ),
                        child: const Center(
                          child: FaIcon(
                            FontAwesomeIcons.camera,
                            color: Color(0xFF131D24),
                            size: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cinzel(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Liga $league • Nível $level • $xp XP',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: AppColors.amareloVale,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _showEditProfileModal(user);
                },
                tooltip: 'Editar dados',
                icon: const FaIcon(
                  FontAwesomeIcons.penToSquare,
                  size: 16,
                  color: AppColors.cinzaMedio,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: levelProgressFraction,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF0C171F),
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.verdeVale),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$currentLevelProgressXp/500 XP',
                style: GoogleFonts.orbitron(
                  color: AppColors.cinzaMedio,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<({String title, String rule, FaIconData icon, bool unlocked, Color accent})>
      _buildAchievementList({
    required int xp,
    required int eventosJogados,
    required int eventosVencidos,
  }) {
    return [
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
  }

  void _showAchievementsSheet(
    List<({String title, String rule, FaIconData icon, bool unlocked, Color accent})> badges,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF131D24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CONQUISTAS',
                style: GoogleFonts.cinzel(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              ...badges.map(
                (b) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: b.unlocked
                              ? b.accent.withValues(alpha: 0.16)
                              : Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: FaIcon(
                            b.icon,
                            size: 15,
                            color: b.unlocked ? b.accent : Colors.white24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.title,
                              style: GoogleFonts.inter(
                                color: b.unlocked ? Colors.white : AppColors.cinzaMedio,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              b.rule,
                              style: GoogleFonts.inter(
                                color: AppColors.cinzaMedio,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        b.unlocked ? Icons.check_circle : Icons.lock_outline,
                        color: b.unlocked ? AppColors.verdeVale : Colors.white24,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHunterMetricsGrid(double balance, int jogados, int vencidos, int xp) {
    final badges = _buildAchievementList(
      xp: xp,
      eventosJogados: jogados,
      eventosVencidos: vencidos,
    );
    final unlockedCount = badges.where((b) => b.unlocked).length;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF1E3A45), width: 1),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            child: Row(
              children: [
                Expanded(
                  child: _buildCompactStat(
                    'SALDO',
                    'R\$ ${balance.toStringAsFixed(2).replaceAll('.', ',')}',
                    AppColors.amareloVale,
                  ),
                ),
                Container(width: 1, height: 28, color: const Color(0xFF1E3A45)),
                Expanded(
                  child: _buildCompactStat(
                    'CAÇADAS',
                    jogados.toString(),
                    const Color(0xFF00A4B4),
                  ),
                ),
                Container(width: 1, height: 28, color: const Color(0xFF1E3A45)),
                Expanded(
                  child: _buildCompactStat(
                    'VITÓRIAS',
                    vencidos.toString(),
                    AppColors.verdeVale,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: const Color(0xFF1E3A45).withValues(alpha: 0.7)),
          InkWell(
            onTap: () => _showAchievementsSheet(badges),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const FaIcon(
                    FontAwesomeIcons.trophy,
                    color: AppColors.amareloVale,
                    size: 13,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Conquistas desbloqueadas: $unlockedCount/${badges.length}',
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.cinzaMedio,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactStat(String label, String value, Color accent) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.orbitron(
            color: accent,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: AppColors.cinzaMedio,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // CARD DE INDICAÇÃO & CONVITE (VIRAL LOOP GAMIFICADO)
  // =========================================================================
  Widget _buildReferralCard(ParseUser user) {
    final inviteCode =
        user.get<String>('referralCode') ??
        'ENIGMA-${user.objectId?.substring(0, 6).toUpperCase() ?? "EXPLORER"}';
    final inviteUrl = AppLinks.playerReferralUrl(inviteCode);
    final hasReferredBy = user.get('referredBy') != null;
    final referralsCount = user.get<num>('referralsCount')?.toInt() ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.amareloVale.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FaIcon(FontAwesomeIcons.gift, color: AppColors.amareloVale, size: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'CONVIDE & GANHE',
                  style: GoogleFonts.cinzel(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.amareloVale.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  referralsCount > 0
                      ? '$referralsCount ${referralsCount == 1 ? "indicado" : "indicados"}'
                      : '+R\$ 2,00 CADA',
                  style: GoogleFonts.orbitron(
                    color: AppColors.amareloVale,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Quando um amigo se cadastrar pelo seu link de convite, vocês dois ganham R\$ 2,00 de bônus automaticamente!',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.8),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0C171F),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1E3A45)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inviteCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.amareloVale,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        inviteUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          color: AppColors.cinzaMedio,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Clipboard.setData(ClipboardData(text: inviteUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Link de indicação copiado!'),
                        backgroundColor: AppColors.verdeVale,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const FaIcon(FontAwesomeIcons.copy, size: 12, color: AppColors.amareloVale),
                  label: Text(
                    'COPIAR',
                    style: GoogleFonts.cinzel(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.amareloVale,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                final text =
                    'Venha caçar tesouros reais comigo no O Enigma! Cadastre-se pelo meu link e ganhe R\$ 2,00 de bônus inicial: $inviteUrl';
                SharePlus.instance.share(ShareParams(text: text));
              },
              icon: const FaIcon(FontAwesomeIcons.shareNodes, size: 13, color: Colors.white),
              label: Text(
                'COMPARTILHAR LINK DE CONVITE',
                style: GoogleFonts.cinzel(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.verdeVale,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          if (!hasReferredBy)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: TextButton(
                  onPressed: () => _openEnterReferralSheet(user),
                  child: Text(
                    'Tenho um código de indicação',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.cinzaMedio,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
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

  Widget _buildAccountSecurityCard(
    ParseUser user,
    String cpf,
    String birthDate,
    String phone,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CONTA & PREFERÊNCIAS',
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            icon: FontAwesomeIcons.fingerprint,
            label: 'CPF (Acesso & Pix)',
            value: _formatMaskedCpf(cpf),
            trailingBadge: 'IMUTÁVEL',
          ),
          Divider(height: 18, color: const Color(0xFF1E3A45).withValues(alpha: 0.6)),
          _buildInfoRow(
            icon: FontAwesomeIcons.cakeCandles,
            label: 'Nascimento',
            value: birthDate.trim().isNotEmpty ? birthDate.trim() : 'Não cadastrada',
            trailingBadge: 'IMUTÁVEL',
          ),
          Divider(height: 18, color: const Color(0xFF1E3A45).withValues(alpha: 0.6)),
          InkWell(
            onTap: () => _showEditProfileModal(user),
            borderRadius: BorderRadius.circular(10),
            child: _buildInfoRow(
              icon: FontAwesomeIcons.phone,
              label: 'Celular / WhatsApp',
              value: _formatPhone(phone),
              trailingBadge: 'EDITAR',
            ),
          ),
          Divider(height: 18, color: const Color(0xFF1E3A45).withValues(alpha: 0.6)),
          Row(
            children: [
              FaIcon(
                SoundService.isMuted
                    ? FontAwesomeIcons.volumeXmark
                    : FontAwesomeIcons.volumeHigh,
                color: AppColors.verdeVale,
                size: 14,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Som ao encontrar relíquia',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      SoundService.isMuted ? 'Silenciado' : 'Ativado',
                      style: GoogleFonts.inter(
                        color: AppColors.cinzaMedio,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: !SoundService.isMuted,
                activeTrackColor: AppColors.verdeVale.withValues(alpha: 0.6),
                activeThumbColor: AppColors.verdeVale,
                onChanged: (_) {
                  HapticFeedback.lightImpact();
                  setState(() {
                    SoundService.toggleMute();
                  });
                },
              ),
            ],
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
  }) {
    return Row(
      children: [
        FaIcon(icon, color: const Color(0xFF00A4B4), size: 14),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  color: AppColors.cinzaMedio,
                  fontSize: 11,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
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
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              trailingBadge,
              style: GoogleFonts.inter(
                color: AppColors.cinzaMedio,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context, WidgetRef ref, ParseUser user) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () {
          HapticFeedback.lightImpact();
          _confirmSignOut(context, ref);
        },
        icon: const FaIcon(
          FontAwesomeIcons.arrowRightFromBracket,
          size: 13,
          color: AppColors.danger,
        ),
        label: Text(
          'SAIR DA CONTA',
          style: GoogleFonts.cinzel(
            fontWeight: FontWeight.w800,
            color: AppColors.danger,
            fontSize: 12,
            letterSpacing: 0.8,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.danger.withValues(alpha: 0.45)),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}
