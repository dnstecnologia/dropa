import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/auth/providers/auth_provider.dart';
import 'package:oenigma/app_admin_mobile/features/auth/screens/login_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/oenigma_admin_logo.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Perfil do Criador / Parceiro dentro do Studio Creator Mobile.
class CreatorProfileScreen extends ConsumerStatefulWidget {
  const CreatorProfileScreen({super.key});

  @override
  ConsumerState<CreatorProfileScreen> createState() =>
      _CreatorProfileScreenState();
}

class _CreatorProfileScreenState extends ConsumerState<CreatorProfileScreen> {
  ParseUser? _user;
  Map<String, int> _metrics = const {
    'totalEvents': 0,
    'openEvents': 0,
    'draftEvents': 0,
    'totalEnigmas': 0,
  };
  Map<String, dynamic>? _tenantSummary;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(creatorRepositoryProvider);
      final user = await repo.getCurrentUser();
      final metrics = await repo.fetchStudioMetrics();
      Map<String, dynamic>? summary;
      try {
        summary = await repo.fetchCreatorProfileSummary();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _user = user;
          _metrics = metrics;
          _tenantSummary = summary;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSignOut() async {
    final confirmed = await showStudioConfirmDialog(
      context,
      title: 'Sair do Estúdio?',
      message: 'Deseja desconectar sua conta de Criador neste dispositivo?',
      confirmLabel: 'SAIR',
      icon: FontAwesomeIcons.rightFromBracket,
    );
    if (!confirmed) return;

    await ref.read(authRepositoryProvider).signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _user?.get<String>('name') ??
        _user?.username ??
        'Criador Parceiro';
    final email = _user?.emailAddress ?? _user?.get<String>('email') ?? '';
    final role = (_user?.get<String>('role') ?? 'creator').toUpperCase();

    return StudioScaffold(
      body: Column(
        children: [
          const StudioGlassHeader(
            title: 'PERFIL DO CRIADOR',
            badgeLabel: 'CONTA PARCEIRA',
            badgeIcon: FontAwesomeIcons.idBadge,
            badgeColor: AppColors.verdeVale,
            showBackButton: false,
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.amareloVale,
              backgroundColor: EnigmaStudioTokens.surface,
              onRefresh: _loadProfile,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  StudioCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const OEnigmaAdminLogo(
                          size: LogoSize.medium,
                          isVertical: true,
                          badgeLabel: 'STUDIO',
                          customSubtitle: 'DROPA STUDIO',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          name.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cinzel(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                        if (email.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            email,
                            style: GoogleFonts.inter(
                              color: EnigmaStudioTokens.mutedText,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        StudioPill(
                          label: 'PERFIL: $role',
                          icon: FontAwesomeIcons.shieldHalved,
                          color: AppColors.amareloVale,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const StudioSectionTitle(
                    title: 'Resumo da Produção',
                    icon: FontAwesomeIcons.chartSimple,
                  ),
                  const SizedBox(height: 10),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.amareloVale,
                        ),
                      ),
                    )
                  else
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.65,
                      children: [
                        _metricCard(
                          'EVENTOS',
                          '${_metrics['totalEvents'] ?? 0}',
                          FontAwesomeIcons.compass,
                          AppColors.verdeVale,
                        ),
                        _metricCard(
                          'PUBLICADOS',
                          '${_metrics['openEvents'] ?? 0}',
                          FontAwesomeIcons.towerBroadcast,
                          AppColors.amareloVale,
                        ),
                        _metricCard(
                          'RASCUNHOS',
                          '${_metrics['draftEvents'] ?? 0}',
                          FontAwesomeIcons.filePen,
                          EnigmaStudioTokens.mutedText,
                        ),
                        _metricCard(
                          'ENIGMAS',
                          '${_metrics['totalEnigmas'] ?? 0}',
                          FontAwesomeIcons.puzzlePiece,
                          AppColors.verdeVale,
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  if (_tenantSummary != null) ...[
                    const StudioSectionTitle(
                      title: 'Tenant & Financeiro (Somente Leitura)',
                      icon: FontAwesomeIcons.coins,
                    ),
                    const SizedBox(height: 10),
                    StudioCard(
                      borderColor: AppColors.amareloVale.withValues(alpha: 0.35),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              StudioPill(
                                label:
                                    (_tenantSummary!['tenantId'] ?? 'TENANT')
                                        .toString(),
                                icon: FontAwesomeIcons.building,
                                color: AppColors.verdeVale,
                                useOrbitron: true,
                              ),
                              const SizedBox(width: 8),
                              StudioPill(
                                label: (_tenantSummary!['tenantStatus'] ==
                                        'suspended')
                                    ? 'SUSPENSO'
                                    : 'ATIVO',
                                icon: (_tenantSummary!['tenantStatus'] ==
                                        'suspended')
                                    ? FontAwesomeIcons.ban
                                    : FontAwesomeIcons.circleCheck,
                                color: (_tenantSummary!['tenantStatus'] ==
                                        'suspended')
                                    ? AppColors.danger
                                    : AppColors.verdeVale,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _summaryRow(
                            'Organização / Tenant',
                            (_tenantSummary!['tenantName'] ?? 'Estúdio').toString(),
                          ),
                          _summaryRow(
                            'Comissão da Plataforma',
                            '${((_tenantSummary!['commissionRate'] as num?) ?? 10).toStringAsFixed(0)}%',
                            isOrbitron: true,
                          ),
                          _summaryRow(
                            'Inscritos Totais',
                            '${_tenantSummary!['totalPlayers'] ?? 0} caçadores',
                            isOrbitron: true,
                          ),
                          _summaryRow(
                            'Receita Bruta Estimada',
                            'R\$ ${((_tenantSummary!['grossRevenue'] as num?) ?? 0).toStringAsFixed(2)}',
                            isOrbitron: true,
                          ),
                          _summaryRow(
                            'Receita Líquida Estimada',
                            'R\$ ${((_tenantSummary!['netRevenue'] as num?) ?? 0).toStringAsFixed(2)}',
                            isOrbitron: true,
                            valueColor: AppColors.amareloVale,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  StudioCard(
                    child: Row(
                      children: [
                        const StudioIconBadge(
                          icon: FontAwesomeIcons.mobileScreenButton,
                          color: AppColors.verdeVale,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DROPA STUDIO • MOBILE-FIRST',
                                style: GoogleFonts.cinzel(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Focado na criação e publicação rápida de eventos, fases, enigmas e pistas em campo.',
                                style: GoogleFonts.inter(
                                  color: EnigmaStudioTokens.mutedText,
                                  fontSize: 11.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  StudioPrimaryButton(
                    label: 'ENCERRAR SESSÃO',
                    icon: FontAwesomeIcons.rightFromBracket,
                    backgroundColor: AppColors.danger,
                    onPressed: _handleSignOut,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(
    String title,
    String value,
    FaIconData icon,
    Color color,
  ) {
    return StudioCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              FaIcon(icon, size: 14, color: color),
              Text(
                value,
                style: GoogleFonts.orbitron(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: GoogleFonts.cinzel(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool isOrbitron = false,
    Color valueColor = Colors.white,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: EnigmaStudioTokens.mutedText,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: isOrbitron
                  ? GoogleFonts.orbitron(
                      color: valueColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    )
                  : GoogleFonts.inter(
                      color: valueColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
