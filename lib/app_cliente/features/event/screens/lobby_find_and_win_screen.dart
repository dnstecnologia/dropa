import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:oenigma/app_cliente/features/event/providers/event_repository_provider.dart';
import 'package:oenigma/app_cliente/features/event/screens/event_details_screen.dart';
import 'package:oenigma/core/models/enigma_model.dart';
import 'package:oenigma/core/models/event_model.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/hunter_arsenal_sheet.dart';

import '../widgets/card_enigma.dart';

// ---------------------------------------------------------------------------
// LOBBY FIND & WIN — Opção A: Painel Tático Compacto e Instantâneo (t = 0)
// ---------------------------------------------------------------------------

class LobbyFindEndWinScreen extends ConsumerStatefulWidget {
  final EventModel event;
  final List<EnigmaModel>? initialEnigmas;
  final Map<String, dynamic>? playerData;

  const LobbyFindEndWinScreen({
    super.key,
    required this.event,
    this.initialEnigmas,
    this.playerData,
  });

  @override
  ConsumerState<LobbyFindEndWinScreen> createState() =>
      _LobbyFindEndWinScreenState();
}

class _LobbyFindEndWinScreenState extends ConsumerState<LobbyFindEndWinScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  Timer? _pollTimer;
  List<EnigmaModel> _enigmas = [];
  bool _isInitialLoading = true;
  bool _isRefreshing = false;
  bool _showRecentlyClosed = false;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    if (widget.initialEnigmas != null) {
      _enigmas = List<EnigmaModel>.from(widget.initialEnigmas!);
      _isInitialLoading = false;
    }

    // Busca imediata em t = 0 (elimina espera de 5s) + atualização periódica em segundo plano
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchEnigmas(silent: !_isInitialLoading);
    });
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _fetchEnigmas(silent: true),
    );
  }

  Future<void> _fetchEnigmas({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() => _isRefreshing = true);
    }
    try {
      final list = await ref
          .read(eventRepositoryProvider)
          .getSafeEventEnigmas(widget.event.id);
      if (!mounted) return;
      setState(() {
        _enigmas = list;
        _isInitialLoading = false;
        _isRefreshing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isInitialLoading = false;
        _isRefreshing = false;
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _openEventDetails() {
    HapticFeedback.lightImpact();
    SoundService.playClick();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventDetailsScreen(
          event: widget.event,
          playerData: widget.playerData ?? const {},
          readOnlyInfo: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final openEnigmas = _enigmas.where((e) => e.status != 'closed').toList()
      ..sort((a, b) {
        final da = a.approxDistanceMeters;
        final db = b.approxDistanceMeters;
        if (da != null && db != null && da != db) return da.compareTo(db);
        if (da != null && db == null) return -1;
        if (da == null && db != null) return 1;
        return a.order.compareTo(b.order);
      });
    final recentClosedEnigmas = _enigmas.where((e) {
      if (e.status != 'closed' || e.closedAt == null) return false;
      return DateTime.now().difference(e.closedAt!).inMinutes < 15;
    }).toList();

    final totalEnigmas = _enigmas.length;
    final closedCount = _enigmas.where((e) => e.status == 'closed').length;
    final progress = totalEnigmas > 0 ? closedCount / totalEnigmas : 0.0;
    final remainingPrize =
        openEnigmas.fold<double>(0.0, (sum, e) => sum + e.prize);
    final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: r'');

    return Scaffold(
      backgroundColor: const Color(0xFF0B1115),
      body: Stack(
        children: [
          Positioned(
            top: -50,
            right: -50,
            child: Container(
              width: 220,
              height: 220,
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
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.amareloVale.withValues(alpha: 0.08),
              ),
            ),
          ),
          SafeArea(
            child: RefreshIndicator(
              color: AppColors.amareloVale,
              backgroundColor: const Color(0xFF131D24),
              onRefresh: () => _fetchEnigmas(silent: false),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // ── HEADER TÁTICO ENXUTO ──────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              _CircleIconButton(
                                icon: FontAwesomeIcons.chevronLeft,
                                color: Colors.white,
                                onTap: () => Navigator.pop(context),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.amareloVale
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.amareloVale
                                            .withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const FaIcon(
                                          FontAwesomeIcons.bolt,
                                          color: AppColors.amareloVale,
                                          size: 11,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'ACHE & GANHE',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.cinzel(
                                              color: AppColors.amareloVale,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _CircleIconButton(
                                icon: FontAwesomeIcons.circleInfo,
                                color: AppColors.cinzaMedio,
                                onTap: _openEventDetails,
                              ),
                              const SizedBox(width: 8),
                              _CircleIconButton(
                                icon: FontAwesomeIcons.toolbox,
                                color: AppColors.amareloVale,
                                borderColor: AppColors.amareloVale
                                    .withValues(alpha: 0.6),
                                onTap: () {
                                  HunterArsenalSheet.show(
                                    context,
                                    eventId: widget.event.id,
                                    onToolsUpdated: () => _fetchEnigmas(
                                      silent: true,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Placar Tático Compacto
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131D24),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF1E3A45),
                                width: 1.1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.event.name.isNotEmpty
                                                ? widget.event.name
                                                : 'Caçada Relâmpago',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.cinzel(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${openEnigmas.length} de $totalEnigmas baús livres',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: AppColors.cinzaMedio,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0B1115),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AppColors.amareloVale
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Text(
                                        'R\$ ${currencyFormat.format(remainingPrize).trim()}',
                                        style: GoogleFonts.orbitron(
                                          color: AppColors.amareloVale,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: progress.clamp(0.0, 1.0),
                                    minHeight: 5,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.06),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      AppColors.verdeVale,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Container(
                                width: 3,
                                height: 15,
                                decoration: BoxDecoration(
                                  gradient: AppColors.gradienteVerdeVale,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'ALVOS DISPONÍVEIS',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.cinzel(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _fetchEnigmas(silent: false),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isRefreshing)
                                      const SizedBox(
                                        width: 11,
                                        height: 11,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.6,
                                          color: AppColors.verdeVale,
                                        ),
                                      )
                                    else
                                      const FaIcon(
                                        FontAwesomeIcons.arrowsRotate,
                                        size: 11,
                                        color: AppColors.verdeVale,
                                      ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'ATUALIZAR',
                                      style: GoogleFonts.cinzel(
                                        color: AppColors.verdeVale,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── CONTEÚDO PRINCIPAL ───────────────────────────────────
                  if (_isInitialLoading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.amareloVale,
                        ),
                      ),
                    )
                  else if (openEnigmas.isEmpty && recentClosedEnigmas.isEmpty)
                    SliverFillRemaining(
                      child: Padding(
                        padding: const EdgeInsets.all(28.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedBuilder(
                              animation: _pulseController,
                              builder: (context, _) {
                                final scale =
                                    1.0 + 0.05 * _pulseController.value;
                                return Transform.scale(
                                  scale: scale,
                                  child: Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.amareloVale
                                          .withValues(alpha: 0.14),
                                      border: Border.all(
                                        color: AppColors.amareloVale
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: const FaIcon(
                                      FontAwesomeIcons.trophy,
                                      size: 28,
                                      color: AppColors.amareloVale,
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 20),
                            ShaderMask(
                              shaderCallback: (rect) => AppColors
                                  .gradienteAmareloVale
                                  .createShader(rect),
                              child: Text(
                                'CAÇADA ENCERRADA!',
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Todos os baús deste evento já foram encontrados.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                color: AppColors.cinzaMedio,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.verdeVale.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: AppColors.verdeVale
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                '$closedCount de $totalEnigmas concluídos',
                                style: GoogleFonts.poppins(
                                  color: AppColors.verdeVale,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    if (openEnigmas.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: CardEnigma(
                                enigma: openEnigmas[index],
                                event: widget.event,
                                allEnigmas: _enigmas,
                                playerData: widget.playerData,
                                animation: _pulseController,
                                onReturned: () => _fetchEnigmas(silent: true),
                              ),
                            ),
                            childCount: openEnigmas.length,
                          ),
                        ),
                      ),
                    if (recentClosedEnigmas.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          child: Column(
                            children: [
                              GestureDetector(
                                onTap: () => setState(
                                  () => _showRecentlyClosed =
                                      !_showRecentlyClosed,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF131D24),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.08,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${recentClosedEnigmas.length} ${recentClosedEnigmas.length == 1 ? 'baú já encontrado' : 'baús já encontrados'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            color: AppColors.cinzaMedio,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FaIcon(
                                        _showRecentlyClosed
                                            ? FontAwesomeIcons.chevronUp
                                            : FontAwesomeIcons.chevronDown,
                                        color: AppColors.cinzaMedio,
                                        size: 11,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_showRecentlyClosed) ...[
                                const SizedBox(height: 10),
                                ...recentClosedEnigmas.map(
                                  (closedItem) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: CardEnigma(
                                      enigma: closedItem,
                                      event: widget.event,
                                      allEnigmas: _enigmas,
                                      playerData: widget.playerData,
                                      animation: _pulseController,
                                      onReturned: () =>
                                          _fetchEnigmas(silent: true),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final Color? borderColor;
  final VoidCallback onTap;

  const _CircleIconButton({
    required this.icon,
    required this.color,
    this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        SoundService.playClick();
        onTap();
      },
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF131D24),
          border: Border.all(
            color: borderColor ?? Colors.white.withValues(alpha: 0.12),
            width: 1.2,
          ),
        ),
        child: Center(
          child: FaIcon(icon, color: color, size: 13),
        ),
      ),
    );
  }
}
