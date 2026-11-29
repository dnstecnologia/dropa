import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:oenigma/core/models/event_model.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import '../services/event_quick_navigator.dart';

class EventCard extends ConsumerStatefulWidget {
  final EventModel event;
  final Map<String, dynamic> playerData;
  final VoidCallback onReturn;
  final bool isGridCompact;

  const EventCard({
    super.key,
    required this.event,
    required this.playerData,
    required this.onReturn,
    this.isGridCompact = false,
  });

  @override
  ConsumerState<EventCard> createState() => _EventCardState();
}

class _EventCardState extends ConsumerState<EventCard> {
  double _scale = 1.0;
  bool _isLaunching = false;

  Future<void> _handleTap() async {
    if (_isLaunching) return;
    setState(() {
      _scale = 1.0;
      _isLaunching = true;
    });
    HapticFeedback.lightImpact();
    SoundService.playClick();
    try {
      await EventQuickNavigator.openFromHome(
        context,
        ref,
        event: widget.event,
        playerData: widget.playerData,
        onReturn: widget.onReturn,
      );
    } finally {
      if (mounted) {
        setState(() => _isLaunching = false);
      }
    }
  }

  Future<void> _openCreatorInstagram(String handle) async {
    HapticFeedback.selectionClick();
    SoundService.playClick();
    final cleanHandle = handle.replaceFirst('@', '').trim();
    if (cleanHandle.isEmpty) return;

    final Uri url = Uri.parse('https://www.instagram.com/$cleanHandle/');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final isClassic = event.eventType == 'classic';
    final isObjeto = event.prizeType == 'objeto';
    final isFree = event.price <= 0;
    final bool isSubscribed = EventQuickNavigator.isSubscribed(
      event,
      widget.playerData,
    );
    final bool isExpressFindAndWin =
        isSubscribed ||
        (isFree &&
            !isClassic &&
            EventQuickNavigator.isLoggedIn(widget.playerData));
    final String? creatorInstagram = event.normalizedCreatorInstagram;
    final String creatorFallback =
        (event.creatorName != null && event.creatorName!.trim().isNotEmpty)
            ? event.creatorName!.trim()
            : 'O Enigma';

    final String displayTitle = isObjeto
        ? (event.name.isNotEmpty
            ? event.name
            : (isClassic ? 'Modo Clássico' : 'Ache & Ganhe'))
        : (event.name.isNotEmpty
            ? event.name
            : (isClassic ? 'Modo Clássico' : 'Ache & Ganhe'));

    final String displayLocation =
        event.location.isNotEmpty && event.location != 'Local não definido'
            ? event.location
            : 'Canaã Dos Carajás';

    final String playersLabel = event.playerCount > 0
        ? '${event.playerCount} na caçada'
        : 'Vagas abertas';

    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.97),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTap: _handleTap,
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Container(
          margin: widget.isGridCompact
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF16242D),
                Color(0xFF101920),
                Color(0xFF0D1419),
              ],
            ),
            borderRadius: BorderRadius.circular(widget.isGridCompact ? 18 : 26),
            border: Border.all(
              color: event.status == 'open'
                  ? AppColors.verdeVale.withValues(alpha: 0.48)
                  : const Color(0xFF1E3A45),
              width: widget.isGridCompact ? 1.2 : 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: widget.isGridCompact ? 0.38 : 0.5),
                blurRadius: widget.isGridCompact ? 12 : 18,
                offset: Offset(0, widget.isGridCompact ? 4 : 7),
              ),
              if (event.status == 'open')
                BoxShadow(
                  color: AppColors.verdeVale.withValues(alpha: 0.14),
                  blurRadius: widget.isGridCompact ? 14 : 22,
                  spreadRadius: -2,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.isGridCompact ? 17 : 25),
            child: LayoutBuilder(
              builder: (context, cardConstraints) {
                if (widget.isGridCompact) {
                  return _buildGridCardBody(
                    context,
                    cardConstraints: cardConstraints,
                    event: event,
                    isClassic: isClassic,
                    isObjeto: isObjeto,
                    isFree: isFree,
                    isSubscribed: isSubscribed,
                    isExpressFindAndWin: isExpressFindAndWin,
                    displayTitle: displayTitle,
                    displayLocation: displayLocation,
                    creatorInstagram: creatorInstagram,
                  );
                }
                final bool isCompact = cardConstraints.hasBoundedHeight &&
                    cardConstraints.maxHeight < 254;
                final double verticalPad = isCompact ? 11.0 : 14.0;
                final double ctaHeight = isCompact ? 41.0 : 46.0;

                return Stack(
                  children: [
                    // Glow ambiental discreto atrás do prêmio
                    Positioned(
                      right: -24,
                      top: -18,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.amareloVale.withValues(alpha: 0.12),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Brilho esmeralda sutil na base
                    Positioned(
                      left: -30,
                      bottom: -35,
                      child: Container(
                        width: 150,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.verdeVale.withValues(alpha: 0.12),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: verticalPad,
                      ),
                      child: Column(
                        mainAxisSize: cardConstraints.hasBoundedHeight
                            ? MainAxisSize.max
                            : MainAxisSize.min,
                        mainAxisAlignment: cardConstraints.hasBoundedHeight
                            ? MainAxisAlignment.spaceBetween
                            : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. TOPO: Prêmio em destaque máximo + Live & Modalidade
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFF3A522,
                                  ).withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(
                                      0xFFF3A522,
                                    ).withValues(alpha: 0.45),
                                    width: 1,
                                  ),
                                ),
                                child: const FaIcon(
                                  FontAwesomeIcons.coins,
                                  color: Color(0xFFF3A522),
                                  size: 13,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'PRÊMIO EM DISPUTA',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFF3A522)
                                            .withValues(alpha: 0.8),
                                        letterSpacing: 0.9,
                                      ),
                                    ),
                                    Text(
                                      event.prize,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.cinzel(
                                        fontSize: isCompact ? 17.5 : 19.5,
                                        fontWeight: FontWeight.w900,
                                        color: const Color(0xFFF3A522),
                                        letterSpacing: 0.4,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              _buildHeaderBadge(
                                icon: isClassic
                                    ? FontAwesomeIcons.trophy
                                    : FontAwesomeIcons.boxOpen,
                                label: isClassic ? 'CLASSIC' : 'ACHE & GANHE',
                              ),
                            ],
                          ),
                          if (!cardConstraints.hasBoundedHeight)
                            SizedBox(height: isCompact ? 6 : 10),

                          // 2. MEIO: Título, Local, @Instagram do Criador e Meta Chips | Showcase Direito
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.cinzel(
                                        fontSize: isCompact ? 15 : 16.5,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        height: 1.18,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    SizedBox(height: isCompact ? 4 : 5),
                                    Row(
                                      children: [
                                        const FaIcon(
                                          FontAwesomeIcons.locationDot,
                                          color: Color(0xFF00A4B4),
                                          size: 11.5,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            displayLocation,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: const Color(0xFF9FB0BC),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: isCompact ? 5 : 6),
                                    // Pill clicável do @ do Criador no Instagram (ou atribuição do criador)
                                    if (creatorInstagram != null)
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _openCreatorInstagram(
                                          creatorInstagram,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0B1115)
                                                .withValues(alpha: 0.85),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: const Color(0xFFF77737)
                                                  .withValues(alpha: 0.45),
                                              width: 1,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const FaIcon(
                                                FontAwesomeIcons.instagram,
                                                color: Color(0xFFF77737),
                                                size: 11,
                                              ),
                                              const SizedBox(width: 5),
                                              Flexible(
                                                child: Text(
                                                  creatorInstagram,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: GoogleFonts.inter(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              FaIcon(
                                                FontAwesomeIcons
                                                    .arrowUpRightFromSquare,
                                                color: Colors.white
                                                    .withValues(alpha: 0.6),
                                                size: 8.5,
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0B1115)
                                              .withValues(alpha: 0.72),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: const Color(0xFF1E3A45),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const FaIcon(
                                              FontAwesomeIcons.instagram,
                                              color: AppColors.cinzaMedio,
                                              size: 10.5,
                                            ),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                'Por $creatorFallback',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.inter(
                                                  color: AppColors.cinzaMedio,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    SizedBox(height: isCompact ? 4 : 6),
                                    Row(
                                      children: [
                                        _buildMiniStat(
                                          FontAwesomeIcons.users,
                                          playersLabel,
                                          AppColors.verdeVale,
                                        ),
                                        const SizedBox(width: 8),
                                        _buildMiniStat(
                                          FontAwesomeIcons.bolt,
                                          event.difficulty,
                                          AppColors.amareloVale,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildPrizeShowcase(
                                isObjeto,
                                event,
                                isCompact: isCompact,
                              ),
                            ],
                          ),
                          if (!cardConstraints.hasBoundedHeight)
                            SizedBox(height: isCompact ? 8 : 12),

                          // 3. BASE DO CARD: CTA de Alta Conversão com Valor + Ação + Seta
                          Container(
                            width: double.infinity,
                            height: ctaHeight,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              gradient: AppColors.gradienteVerdeVale,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.verdeVale.withValues(
                                    alpha: 0.36,
                                  ),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    isSubscribed
                                        ? 'INSCRITO'
                                        : (isFree
                                            ? 'GRÁTIS'
                                            : 'R\$ ${event.price.toStringAsFixed(2).replaceAll('.', ',')}'),
                                    style: GoogleFonts.orbitron(
                                      color: (isSubscribed || isFree)
                                          ? const Color(0xFF9DF7C3)
                                          : AppColors.amareloVale,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    isSubscribed
                                        ? 'CONTINUAR CAÇADA'
                                        : (isExpressFindAndWin
                                            ? 'CAÇAR AGORA'
                                            : (isFree
                                                ? 'RESGATAR VAGA'
                                                : 'ENTRAR NA CAÇADA')),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cinzel(
                                      color: Colors.white,
                                      fontSize: isCompact ? 11.5 : 12.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: _isLaunching
                                        ? const SizedBox(
                                            width: 13,
                                            height: 13,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : FaIcon(
                                            isSubscribed
                                                ? FontAwesomeIcons.play
                                                : FontAwesomeIcons.arrowRight,
                                            color: Colors.white,
                                            size: 11.5,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (event.status == 'closed')
                      Positioned.fill(
                        child: _buildFinishedOverlay(context, event),
                      ),
                    if (event.status == 'dev')
                      Positioned.fill(child: _buildComingSoonOverlay()),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGridCardBody(
    BuildContext context, {
    required BoxConstraints cardConstraints,
    required EventModel event,
    required bool isClassic,
    required bool isObjeto,
    required bool isFree,
    required bool isSubscribed,
    required bool isExpressFindAndWin,
    required String displayTitle,
    required String displayLocation,
    required String? creatorInstagram,
  }) {
    final bool isTight =
        cardConstraints.hasBoundedHeight && cardConstraints.maxHeight < 156;
    final String priceBadge = isSubscribed
        ? 'ATIVO'
        : (isFree
            ? 'GRÁTIS'
            : 'R\$${event.price.toStringAsFixed(event.price % 1 == 0 ? 0 : 2).replaceAll('.', ',')}');

    final String ctaLabel = isSubscribed
        ? 'CONTINUAR'
        : (isExpressFindAndWin
            ? 'CAÇAR'
            : (isFree ? 'RESGATAR' : 'ENTRAR'));

    return Stack(
      children: [
        Positioned(
          right: -18,
          top: -18,
          child: Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.amareloVale.withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(isTight ? 8.0 : 11.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Topo compacto: modalidade + badge de status/preço
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C242C),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF00A4B4).withValues(alpha: 0.45),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FaIcon(
                            isClassic
                                ? FontAwesomeIcons.trophy
                                : FontAwesomeIcons.bolt,
                            size: 8.5,
                            color: const Color(0xFF00A4B4),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              isClassic ? 'CLASSIC' : 'ACHE',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.cinzel(
                                color: const Color(0xFF00A4B4),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (isSubscribed || isFree)
                            ? const Color(0xFF9DF7C3).withValues(alpha: 0.4)
                            : AppColors.amareloVale.withValues(alpha: 0.4),
                        width: 0.9,
                      ),
                    ),
                    child: Text(
                      priceBadge,
                      style: GoogleFonts.orbitron(
                        color: (isSubscribed || isFree)
                            ? const Color(0xFF9DF7C3)
                            : AppColors.amareloVale,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: isTight ? 4 : 7),

              // Bloco central adaptativo (prêmio + título + local + @insta)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        FaIcon(
                          isObjeto
                              ? FontAwesomeIcons.gift
                              : FontAwesomeIcons.coins,
                          color: const Color(0xFFF3A522),
                          size: isTight ? 11 : 12.5,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            event.prize,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cinzel(
                              color: const Color(0xFFF3A522),
                              fontSize: isTight ? 12.5 : 14,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                        ),
                        if (!isTight &&
                            isObjeto &&
                            event.prizeImageUrl != null &&
                            event.prizeImageUrl!.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: CachedNetworkImage(
                              imageUrl: event.prizeImageUrl!,
                              width: 24,
                              height: 24,
                              fit: BoxFit.contain,
                              errorWidget: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: isTight ? 3 : 4),
                    Text(
                      displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cinzel(
                        color: Colors.white,
                        fontSize: isTight ? 11 : 12,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.locationDot,
                          color: Color(0xFF00A4B4),
                          size: 9.5,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            displayLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: const Color(0xFF9FB0BC),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!isTight && creatorInstagram != null) ...[
                      const SizedBox(height: 4),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openCreatorInstagram(creatorInstagram),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const FaIcon(
                              FontAwesomeIcons.instagram,
                              color: Color(0xFFF77737),
                              size: 9.5,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                creatorInstagram,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: Colors.white70,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              SizedBox(height: isTight ? 3 : 6),

              // Botão CTA compacto na base do card
              Container(
                height: isTight ? 26 : 31,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  gradient: AppColors.gradienteVerdeVale,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isLaunching)
                      const SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: Colors.white,
                        ),
                      )
                    else ...[
                      Flexible(
                        child: Text(
                          ctaLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cinzel(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      FaIcon(
                        isSubscribed
                            ? FontAwesomeIcons.play
                            : FontAwesomeIcons.arrowRight,
                        color: Colors.white,
                        size: 9,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (event.status == 'closed')
          Positioned.fill(child: _buildFinishedOverlay(context, event)),
        if (event.status == 'dev')
          Positioned.fill(child: _buildComingSoonOverlay()),
      ],
    );
  }

  Widget _buildMiniStat(FaIconData icon, String label, Color accent) {
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(icon, size: 9.5, color: accent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: const Color(0xFFAEC0CB),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBadge({required dynamic icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0C242C),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF00A4B4).withValues(alpha: 0.5),
          width: 1.1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(icon, size: 9, color: const Color(0xFF00A4B4)),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.cinzel(
              color: const Color(0xFF00A4B4),
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrizeShowcase(
    bool isObjeto,
    EventModel event, {
    bool isCompact = false,
  }) {
    return SizedBox(
      width: isCompact ? 104 : 122,
      height: isCompact ? 84 : 104,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 4,
            bottom: 12,
            child: Container(
              width: isCompact ? 66 : 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFF3A522).withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            bottom: 10,
            left: 4,
            right: 4,
            child: isObjeto &&
                    event.prizeImageUrl != null &&
                    event.prizeImageUrl!.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl:
                        (event.prizeImageUrl!.contains('iphone17_PNG39') &&
                                event.prizeImageUrl!.contains('back4app.com'))
                            ? 'https://pngimg.com/uploads/iphone17/iphone17_PNG39.png'
                            : event.prizeImageUrl!,
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.verdeVale,
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => Center(
                      child: FaIcon(
                        FontAwesomeIcons.gift,
                        color: const Color(0xFFF3A522),
                        size: isCompact ? 32 : 38,
                      ),
                    ),
                  )
                : Center(
                    child: FaIcon(
                      FontAwesomeIcons.sackDollar,
                      color: const Color(0xFFF3A522),
                      size: isCompact ? 42 : 52,
                    ),
                  ),
          ),
          Positioned(
            bottom: 0,
            right: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFB300), Color(0xFFF57C00)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFFFFF176).withValues(alpha: 0.6),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FaIcon(
                    FontAwesomeIcons.trophy,
                    color: Color(0xFF131D24),
                    size: 8.5,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '1º LUGAR',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF131D24),
                      fontWeight: FontWeight.w900,
                      fontSize: 9,
                      letterSpacing: 0.5,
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

  // Overlay para evento finalizado
  Widget _buildFinishedOverlay(BuildContext context, EventModel event) {
    final String winnerFirstName = event.winnerName?.split(' ').first ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Lottie.asset('assets/animations/trofel.json', height: 76),
              const SizedBox(height: 6),
              Text(
                'FINALIZADO',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  letterSpacing: 3,
                ),
              ),
              if (winnerFirstName.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.verdeValeLight,
                      backgroundImage: event.winnerPhotoURL != null
                          ? NetworkImage(event.winnerPhotoURL!)
                          : null,
                      child: event.winnerPhotoURL == null
                          ? const FaIcon(
                              FontAwesomeIcons.solidUser,
                              size: 12,
                              color: AppColors.verdeVale,
                            )
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Vencedor: $winnerFirstName',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Overlay para evento em breve
  Widget _buildComingSoonOverlay() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.amareloVale.withValues(alpha: 0.2),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.hourglassHalf,
                  color: AppColors.amareloVale,
                  size: 30,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'EM BREVE',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  letterSpacing: 4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
