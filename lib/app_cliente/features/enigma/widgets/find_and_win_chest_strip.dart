import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:oenigma/app_cliente/features/enigma/controllers/enigma_controller.dart';
import 'package:oenigma/core/models/enigma_model.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Faixa tática compacta de seleção rápida entre múltiplos baús no modo Ache & Ganhe (Opção B)
/// integrada com acesso em 1 toque ao Painel Tático completo (Opção A).
class FindAndWinChestStrip extends StatelessWidget {
  final EnigmaController controller;
  final VoidCallback? onOpenEventDetails;

  const FindAndWinChestStrip({
    super.key,
    required this.controller,
    this.onOpenEventDetails,
  });

  @override
  Widget build(BuildContext context) {
    final enigmas = controller.orderedFindAndWinEnigmas;
    if (enigmas.length <= 1) return const SizedBox.shrink();

    final availableCount = controller.availableFindAndWinCount;
    final totalCount = controller.totalFindAndWinCount;
    final remainingPrize = controller.remainingFindAndWinPrize;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF101920),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: availableCount > 0
                      ? AppColors.verdeVale
                      : AppColors.amareloVale,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '$availableCount/$totalCount BAÚS LIVRES • R\$ ${remainingPrize.toStringAsFixed(0)} EM JOGO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.orbitron(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (onOpenEventDetails != null) ...[
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    SoundService.playClick();
                    onOpenEventDetails!();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131D24),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF1E3A45)),
                    ),
                    child: const FaIcon(
                      FontAwesomeIcons.circleInfo,
                      color: AppColors.cinzaMedio,
                      size: 10.5,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              GestureDetector(
                onTap: () => showFindAndWinTacticalSheet(
                  context,
                  controller: controller,
                  onOpenEventDetails: onOpenEventDetails,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.verdeVale.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.verdeVale.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.layerGroup,
                        color: AppColors.verdeVale,
                        size: 9.5,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'ALVOS',
                        style: GoogleFonts.cinzel(
                          color: AppColors.verdeVale,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: enigmas.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final enigma = enigmas[index];
                final isSelected = enigma.id == controller.currentEnigma.id;
                final isClosed = enigma.status == 'closed';

                final Color accent = isClosed
                    ? AppColors.cinzaMedio
                    : (isSelected ? AppColors.amareloVale : AppColors.verdeVale);

                final String label = enigma.title.trim().isNotEmpty
                    ? enigma.title.trim()
                    : 'Baú #${enigma.order}';

                return GestureDetector(
                  onTap: () => controller.switchEnigma(enigma, context),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.amareloVale.withValues(alpha: 0.16)
                          : (isClosed
                              ? const Color(0xFF0B1115)
                              : const Color(0xFF131D24)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.amareloVale
                            : accent.withValues(alpha: isClosed ? 0.25 : 0.45),
                        width: isSelected ? 1.4 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FaIcon(
                          isClosed
                              ? FontAwesomeIcons.circleCheck
                              : _typeIcon(enigma.type),
                          size: 11,
                          color: accent,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 112),
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cinzel(
                              color: isClosed ? Colors.white38 : Colors.white,
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                              decoration: isClosed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isClosed
                                ? 'OK'
                                : (enigma.approxDistanceLabel != null
                                    ? 'R\$ ${enigma.prize.toStringAsFixed(0)} • ${enigma.approxDistanceLabel}'
                                    : 'R\$ ${enigma.prize.toStringAsFixed(0)}'),
                            style: GoogleFonts.orbitron(
                              color: accent,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static FaIconData _typeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'qrcode':
        return FontAwesomeIcons.qrcode;
      case 'gps':
        return FontAwesomeIcons.locationDot;
      case 'audio':
        return FontAwesomeIcons.headphones;
      case 'photo':
        return FontAwesomeIcons.image;
      default:
        return FontAwesomeIcons.scroll;
    }
  }
}

/// Painel Tático completo dos baús (Opção A) exibido sobre a tela sem empilhar rotas.
Future<void> showFindAndWinTacticalSheet(
  BuildContext context, {
  required EnigmaController controller,
  VoidCallback? onOpenEventDetails,
}) {
  HapticFeedback.lightImpact();
  SoundService.playOpen();

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      bool showClosed = false;
      return ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final all = controller.orderedFindAndWinEnigmas;
          final openChests = all.where((e) => e.status != 'closed').toList();
          final closedChests = all.where((e) => e.status == 'closed').toList();
          final progress = all.isEmpty ? 0.0 : closedChests.length / all.length;
          final currencyFormat = NumberFormat.currency(
            locale: 'pt_BR',
            symbol: r'',
          );

          return StatefulBuilder(
            builder: (context, setModalState) {
              return Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF0E171D),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(
                    top: BorderSide(color: Color(0xFF1E3A45), width: 1.4),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const FaIcon(
                                    FontAwesomeIcons.crosshairs,
                                    color: AppColors.amareloVale,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 9),
                                  Flexible(
                                    child: Text(
                                      'ALVOS DA CAÇADA',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.cinzel(
                                        color: Colors.white,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.9,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (onOpenEventDetails != null)
                              IconButton(
                                tooltip: 'Detalhes do Evento',
                                icon: const FaIcon(
                                  FontAwesomeIcons.circleInfo,
                                  color: AppColors.cinzaMedio,
                                  size: 16,
                                ),
                                onPressed: () {
                                  Navigator.of(sheetCtx).pop();
                                  onOpenEventDetails();
                                },
                              ),
                            IconButton(
                              tooltip: 'Atualizar',
                              icon: const FaIcon(
                                FontAwesomeIcons.arrowsRotate,
                                color: AppColors.verdeVale,
                                size: 15,
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                controller.refreshFindAndWinEnigmas();
                              },
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: AppColors.cinzaMedio,
                              ),
                              onPressed: () => Navigator.of(sheetCtx).pop(),
                            ),
                          ],
                        ),
                      ),
                      // Placar compacto
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131D24),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFF1E3A45)),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${openChests.length} de ${all.length} baús livres',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'R\$ ${currencyFormat.format(controller.remainingFindAndWinPrize).trim()} em jogo',
                                    style: GoogleFonts.orbitron(
                                      color: AppColors.amareloVale,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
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
                                      Colors.white.withValues(alpha: 0.08),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    AppColors.verdeVale,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                          children: [
                            ...openChests.map((enigma) {
                              final isCurrent =
                                  enigma.id == controller.currentEnigma.id;
                              return _TacticalChestTile(
                                enigma: enigma,
                                isCurrent: isCurrent,
                                isClosed: false,
                                currencyFormat: currencyFormat,
                                onTap: () async {
                                  Navigator.of(sheetCtx).pop();
                                  await controller.switchEnigma(
                                    enigma,
                                    context,
                                  );
                                },
                              );
                            }),
                            if (closedChests.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              GestureDetector(
                                onTap: () => setModalState(
                                  () => showClosed = !showClosed,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0B1115),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.07),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${closedChests.length} ${closedChests.length == 1 ? 'baú já encontrado' : 'baús já encontrados'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            color: AppColors.cinzaMedio,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FaIcon(
                                        showClosed
                                            ? FontAwesomeIcons.chevronUp
                                            : FontAwesomeIcons.chevronDown,
                                        color: AppColors.cinzaMedio,
                                        size: 11,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (showClosed) ...[
                                const SizedBox(height: 8),
                                ...closedChests.map(
                                  (enigma) => _TacticalChestTile(
                                    enigma: enigma,
                                    isCurrent: false,
                                    isClosed: true,
                                    currencyFormat: currencyFormat,
                                    onTap: () => controller.switchEnigma(
                                      enigma,
                                      context,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    },
  );
}

class _TacticalChestTile extends StatelessWidget {
  final EnigmaModel enigma;
  final bool isCurrent;
  final bool isClosed;
  final NumberFormat currencyFormat;
  final VoidCallback onTap;

  const _TacticalChestTile({
    required this.enigma,
    required this.isCurrent,
    required this.isClosed,
    required this.currencyFormat,
    required this.onTap,
  });

  String _typeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'qrcode':
        return 'QR Code';
      case 'gps':
        return 'Local / GPS';
      case 'audio':
        return 'Áudio';
      case 'photo':
        return 'Imagem';
      default:
        return 'Charada';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color statusColor = isClosed
        ? AppColors.cinzaMedio
        : (isCurrent ? AppColors.amareloVale : AppColors.verdeVale);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF131D24),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCurrent
                ? AppColors.amareloVale.withValues(alpha: 0.7)
                : statusColor.withValues(alpha: 0.3),
            width: isCurrent ? 1.4 : 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: statusColor.withValues(alpha: 0.14),
                border: Border.all(color: statusColor.withValues(alpha: 0.4)),
              ),
              child: Center(
                child: FaIcon(
                  isClosed
                      ? FontAwesomeIcons.circleCheck
                      : FindAndWinChestStrip._typeIcon(enigma.type),
                  color: statusColor,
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
                    enigma.title.trim().isNotEmpty
                        ? enigma.title.trim()
                        : 'Baú #${enigma.order}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cinzel(
                      color: isClosed ? Colors.white54 : Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      _typeLabel(enigma.type),
                      enigma.difficulty,
                      'R\$ ${currencyFormat.format(enigma.prize).trim()}',
                      if (!isClosed && enigma.approxDistanceLabel != null)
                        enigma.approxDistanceLabel!,
                    ].join(' • '),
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
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isClosed
                    ? Colors.white.withValues(alpha: 0.06)
                    : statusColor.withValues(alpha: isCurrent ? 0.2 : 0.9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isClosed ? 'OK' : (isCurrent ? 'ATUAL' : 'CAÇAR'),
                style: GoogleFonts.cinzel(
                  color: isClosed
                      ? AppColors.cinzaMedio
                      : (isCurrent ? AppColors.amareloVale : Colors.white),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
