import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:oenigma/app_cliente/features/enigma/controllers/enigma_controller.dart';
import 'package:oenigma/app_cliente/features/enigma/screens/scanner_screen.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/ar_lens_widget.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/enigma_dialogs.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/map_radius_widget.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/radar_widget.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/relic_corner_painter.dart';
import 'package:oenigma/app_cliente/features/enigma/widgets/tactical_tools_onboarding_banner.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Área de Ação e Ferramentas Táticas: contextual por tipo de desafio.
class EnigmaTacticalArea extends StatefulWidget {
  final EnigmaController controller;
  final VoidCallback onShake;
  final VoidCallback onEnigmaSolved;

  const EnigmaTacticalArea({
    super.key,
    required this.controller,
    required this.onShake,
    required this.onEnigmaSolved,
  });

  @override
  State<EnigmaTacticalArea> createState() => _EnigmaTacticalAreaState();
}

class _EnigmaTacticalAreaState extends State<EnigmaTacticalArea> {
  final TextEditingController _inlineAnswerCtrl = TextEditingController();

  EnigmaController get controller => widget.controller;
  VoidCallback get onShake => widget.onShake;
  VoidCallback get onEnigmaSolved => widget.onEnigmaSolved;

  @override
  void dispose() {
    _inlineAnswerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isGpsEnigma = controller.isGpsEnigma;
    final isActionReady = controller.isActionReady;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1E3A45), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Barra de Proximidade (Instinto do Explorador) - Compacta e Elegante
            _buildProximityStrip(context, isGpsEnigma),

            const SizedBox(height: 14),

            // 2. Seletor de Instrumentos em Segmented Control Moderno
            _buildExpeditionTabSelector(isActionReady),

            const SizedBox(height: 16),

            if (controller.selectedTacticalTab > 0)
              const TacticalToolsOnboardingBanner(),

            // 3. Conteúdo da Aba Ativa
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _buildCurrentTabContent(
                context,
                isActionReady,
                isGpsEnigma,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms);
  }

  // --- 1. STRIP DE PROXIMIDADE (COMPACTA, MODERNA, SEM CAIXAS ANINHADAS) ---
  Widget _buildProximityStrip(BuildContext context, bool isGpsEnigma) {
    final distance = controller.distance;

    if (!isGpsEnigma && distance == null) {
      final isQr = controller.currentEnigma.type.toLowerCase() == 'qrcode';
      if (!isQr) {
        return const SizedBox.shrink();
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0F171B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            const FaIcon(
              FontAwesomeIcons.qrcode,
              color: AppColors.verdeVale,
              size: 13,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Aponte a câmera para o QR Code físico do desafio.',
                style: GoogleFonts.inter(
                  color: AppColors.cinzaMedio,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    int gemLevel = 1;
    String label = 'TRILHA DA EXPEDIÇÃO';
    Color accentColor = AppColors.cinzaMedio;
    dynamic icon = FontAwesomeIcons.compass;

    if (distance != null) {
      if (distance <= 25) {
        gemLevel = 5;
        label = 'RELÍQUIA AO SEU ALCANCE!';
        accentColor = AppColors.verdeVale;
        icon = FontAwesomeIcons.bullseye;
      } else if (distance <= 75) {
        gemLevel = 4;
        label = 'FERVENDO! MUITO PRÓXIMO';
        accentColor = AppColors.amareloVale;
        icon = FontAwesomeIcons.fire;
      } else if (distance <= 150) {
        gemLevel = 3;
        label = 'AQUECENDO • PASSO CERTO';
        accentColor = AppColors.amareloValeAlt;
        icon = FontAwesomeIcons.personWalking;
      } else if (distance <= 300) {
        gemLevel = 2;
        label = 'TRILHA FRIA • SIGA EM FRENTE';
        accentColor = AppColors.cinzaMedio;
        icon = FontAwesomeIcons.route;
      } else {
        gemLevel = 1;
        label = 'DISTANTE NAS RUÍNAS';
        accentColor = AppColors.cinzaMedio.withValues(alpha: 0.7);
        icon = FontAwesomeIcons.snowflake;
      }
    }

    final accuracy = controller.gpsAccuracy;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F171B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FaIcon(icon, color: accentColor, size: 12),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.cinzel(
                    color: accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),

              // 5 Gemas Sagradas em Losango Compacto
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (index) {
                  final active = index < gemLevel;
                  return Transform.rotate(
                    angle: 0.785398, // 45 graus
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: 7.0,
                      height: 7.0,
                      decoration: BoxDecoration(
                        color: active ? accentColor : Colors.white12,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                  );
                }),
              ),

              if (distance != null) ...[
                const SizedBox(width: 10),
                Text(
                  '${distance.toInt()}m',
                  style: GoogleFonts.cinzel(
                    color: accentColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ],
          ),
          if (isGpsEnigma || distance != null || accuracy != null) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    accuracy != null
                        ? 'Precisão GPS: ±${accuracy.round()}m'
                        : (controller.gpsStatusMessage ??
                              'Aguardando satélite GPS...'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.orbitron(
                      color: accuracy != null && accuracy <= 25
                          ? AppColors.verdeVale
                          : AppColors.cinzaMedio,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => controller.recalibrateGps(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131D24),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.amareloVale.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.crosshairs,
                          size: 9.5,
                          color: AppColors.amareloVale,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Recalibrar',
                          style: GoogleFonts.cinzel(
                            color: AppColors.amareloVale,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // --- 2. SELETOR DE INSTRUMENTOS (CONTEXTUAL E MINIMALISTA) ---
  Widget _buildExpeditionTabSelector(bool isActionReady) {
    final hasAnyActiveTool =
        controller.hasAr || controller.hasRadar || controller.hasMap;
    if (!hasAnyActiveTool) {
      return const SizedBox.shrink();
    }

    final type = controller.currentEnigma.type.toLowerCase();
    final mainTabTitle = type == 'qrcode'
        ? 'LENTE QR'
        : (controller.isGpsEnigma ? 'ALVO GPS' : 'RESPONDER');

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF0F171B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          _buildTabPill(
            index: 0,
            title: mainTabTitle,
            icon: type == 'qrcode'
                ? FontAwesomeIcons.qrcode
                : (controller.isGpsEnigma
                      ? FontAwesomeIcons.locationDot
                      : FontAwesomeIcons.key),
            badgeColor: isActionReady
                ? AppColors.verdeVale
                : AppColors.cinzaMedio,
          ),
          if (controller.hasAr) ...[
            const SizedBox(width: 3),
            _buildTabPill(
              index: 1,
              title: 'VISÃO AR',
              icon: FontAwesomeIcons.eye,
              badgeColor: AppColors.verdeVale,
              isLocked: false,
            ),
          ],
          if (controller.hasRadar) ...[
            const SizedBox(width: 3),
            _buildTabPill(
              index: 2,
              title: 'RADAR',
              icon: FontAwesomeIcons.satelliteDish,
              badgeColor: AppColors.verdeVale,
              isLocked: false,
            ),
          ],
          if (controller.hasMap) ...[
            const SizedBox(width: 3),
            _buildTabPill(
              index: 3,
              title: 'MAPA',
              icon: FontAwesomeIcons.mapLocationDot,
              badgeColor: AppColors.verdeVale,
              isLocked: false,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required int index,
    required String title,
    required dynamic icon,
    required Color badgeColor,
    bool isLocked = false,
  }) {
    final bool isSelected = controller.selectedTacticalTab == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          controller.setSelectedTacticalTab(index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.verdeVale.withValues(alpha: 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isSelected
                  ? AppColors.verdeVale.withValues(alpha: 0.6)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FaIcon(
                icon,
                color: isSelected ? Colors.white : AppColors.cinzaMedio,
                size: 10,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cinzel(
                    color: isSelected ? Colors.white : AppColors.cinzaMedio,
                    fontSize: 9.0,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              if (isLocked) ...[
                const SizedBox(width: 3),
                const FaIcon(
                  FontAwesomeIcons.lock,
                  color: AppColors.amareloVale,
                  size: 7.5,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentTabContent(
    BuildContext context,
    bool isActionReady,
    bool isGpsEnigma,
  ) {
    switch (controller.selectedTacticalTab) {
      case 1:
        return _buildArTab(context);
      case 2:
        return _buildRadarTab(context);
      case 3:
        return _buildMapTab(context);
      case 0:
      default:
        return _buildRelicScannerTab(context, isActionReady, isGpsEnigma);
    }
  }

  // --- ABA 0: AÇÃO CONTEXTUAL DO DESAFIO (TEXTO INLINE, GPS OU QR CODE) ---
  Widget _buildRelicScannerTab(
    BuildContext context,
    bool isActionReady,
    bool isGpsEnigma,
  ) {
    final challengeType = controller.currentEnigma.type.toLowerCase();
    final isQrChallenge = challengeType == 'qrcode';

    if (!isGpsEnigma && !isQrChallenge) {
      return Column(
        key: const ValueKey('inline_answer_tab'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _inlineAnswerCtrl,
            enabled: !controller.isBlocked && !controller.isLoading,
            textInputAction: TextInputAction.done,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF0F171B),
              hintText: 'Digite sua resposta ou senha aqui...',
              hintStyle: GoogleFonts.inter(
                color: Colors.white30,
                fontSize: 13.5,
              ),
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: FaIcon(
                  FontAwesomeIcons.key,
                  color: AppColors.amareloVale,
                  size: 14,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.verdeVale,
                  width: 1.4,
                ),
              ),
            ),
            onSubmitted: (_) {
              final text = _inlineAnswerCtrl.text.trim();
              if (text.isEmpty || controller.isBlocked || controller.isLoading) {
                return;
              }
              controller.handleAction(
                'validateCode',
                context: context,
                code: text,
                onEnigmaSolved: onEnigmaSolved,
                onShake: onShake,
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Maiúsculas e acentos não importam • 3 tentativas antes da pausa de 3 min',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: AppColors.cinzaMedio,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: isActionReady
                  ? AppColors.gradienteVerdeVale
                  : const LinearGradient(
                      colors: [Color(0xFF243034), Color(0xFF192225)],
                    ),
            ),
            child: ElevatedButton.icon(
              onPressed: isActionReady && !controller.isLoading
                  ? () {
                      final text = _inlineAnswerCtrl.text.trim();
                      if (text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Digite sua resposta antes de enviar.'),
                            backgroundColor: AppColors.amareloVale,
                          ),
                        );
                        return;
                      }
                      HapticFeedback.mediumImpact();
                      controller.handleAction(
                        'validateCode',
                        context: context,
                        code: text,
                        onEnigmaSolved: onEnigmaSolved,
                        onShake: onShake,
                      );
                    }
                  : null,
              icon: FaIcon(
                controller.isBlocked
                    ? FontAwesomeIcons.hourglassHalf
                    : FontAwesomeIcons.check,
                color: isActionReady ? Colors.white : Colors.white38,
                size: 14,
              ),
              label: Text(
                controller.isBlocked ? 'EM PAUSA DE SEGURANÇA' : 'VERIFICAR RESPOSTA',
                style: GoogleFonts.cinzel(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: isActionReady ? Colors.white : Colors.white38,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                minimumSize: const Size(double.infinity, 48),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      key: const ValueKey('relic_scanner_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: const Color(0xFF0F171B),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isActionReady
                    ? AppColors.verdeVale.withValues(alpha: 0.55)
                    : AppColors.amareloVale.withValues(alpha: 0.35),
                width: 1.2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(84, 84),
                  painter: RelicCornerPainter(
                    color: isActionReady
                        ? AppColors.verdeVale
                        : AppColors.amareloVale,
                    cornerLength: 14,
                    strokeWidth: 1.8,
                    showStuds: false,
                  ),
                ),
                FaIcon(
                  isQrChallenge
                      ? FontAwesomeIcons.qrcode
                      : (isActionReady
                            ? FontAwesomeIcons.locationArrow
                            : FontAwesomeIcons.locationDot),
                  color: isActionReady
                      ? AppColors.verdeVale
                      : AppColors.amareloVale,
                  size: 30,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Texto Informativo / Aviso de Proximidade em linguagem simples
        if (isGpsEnigma && !controller.isNear) ...[
          Center(
            child: InkWell(
              onTap:
                  (!controller.hasGpsPermission || controller.distance == null)
                  ? () => controller.initializeGpsListener(context)
                  : null,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: (!controller.hasGpsPermission)
                      ? AppColors.danger.withValues(alpha: 0.15)
                      : AppColors.amareloVale.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (!controller.hasGpsPermission)
                        ? AppColors.danger.withValues(alpha: 0.5)
                        : AppColors.amareloVale.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FaIcon(
                      (!controller.hasGpsPermission)
                          ? FontAwesomeIcons.locationCrosshairs
                          : FontAwesomeIcons.triangleExclamation,
                      color: (!controller.hasGpsPermission)
                          ? AppColors.danger
                          : AppColors.amareloVale,
                      size: 11,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        controller.distance != null
                            ? 'Vá até a área do desafio: faltam ${controller.distance!.toInt()}m (libera abaixo de 100m)'
                            : (controller.gpsStatusMessage ??
                                  'Buscando sua localização GPS... (Toque para atualizar)'),
                        style: GoogleFonts.inter(
                          color: (!controller.hasGpsPermission)
                              ? AppColors.danger
                              : AppColors.amareloVale,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (controller.hasMap || controller.hasAr) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  controller.setSelectedTacticalTab(controller.hasMap ? 3 : 1);
                },
                icon: FaIcon(
                  controller.hasMap
                      ? FontAwesomeIcons.mapLocationDot
                      : FontAwesomeIcons.eye,
                  size: 11,
                  color: AppColors.amareloVale,
                ),
                label: Text(
                  controller.hasMap ? 'VER LOCAL NO MAPA' : 'ABRIR VISÃO AR',
                  style: GoogleFonts.cinzel(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.amareloVale,
                  ),
                ),
              ),
            ),
          ],
        ] else ...[
          Center(
            child: Text(
              isQrChallenge
                  ? 'Encontre a placa física com QR Code no local e escaneie.'
                  : 'Você está na área do desafio! Escaneie ou confirme o código local.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: AppColors.cinzaMedio,
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Botão Principal Contextual (QR ou GPS)
        Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: isActionReady
                    ? AppColors.gradienteVerdeVale
                    : const LinearGradient(
                        colors: [Color(0xFF243034), Color(0xFF192225)],
                      ),
              ),
              child: ElevatedButton.icon(
                onPressed: isActionReady
                    ? () {
                        HapticFeedback.heavyImpact();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => ScannerScreen(
                              onScan: (scannedCode) => controller.handleAction(
                                'validateCode',
                                context: context,
                                code: scannedCode,
                                onEnigmaSolved: onEnigmaSolved,
                                onShake: onShake,
                              ),
                            ),
                          ),
                        );
                      }
                    : null,
                icon: FaIcon(
                  controller.isBlocked
                      ? FontAwesomeIcons.hourglassHalf
                      : FontAwesomeIcons.camera,
                  color: isActionReady ? Colors.white : Colors.white38,
                  size: 14,
                ),
                label: Text(
                  controller.isBlocked
                      ? 'EM PAUSA DE SEGURANÇA'
                      : (isActionReady
                            ? (isQrChallenge
                                  ? 'ESCANEAR QR CODE'
                                  : 'VALIDAR NO LOCAL')
                            : 'APROXIME-SE DO LOCAL'),
                  style: GoogleFonts.cinzel(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    color: isActionReady ? Colors.white : Colors.white38,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
            )
            .animate(onPlay: (c) => c.repeat())
            .shimmer(
              duration: 2600.ms,
              color: AppColors.amareloVale.withValues(alpha: 0.25),
            ),

        const SizedBox(height: 6),

        // Atalho de Inscrição Manual
        Center(
          child: TextButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              EnigmaDialogs.openManualCodeSheet(
                context,
                onCodeSubmitted: (code) => controller.handleAction(
                  'validateCode',
                  context: context,
                  code: code,
                  onEnigmaSolved: onEnigmaSolved,
                  onShake: onShake,
                ),
              );
            },
            icon: const FaIcon(
              FontAwesomeIcons.keyboard,
              color: AppColors.amareloVale,
              size: 11,
            ),
            label: Text(
              'Câmera não leu? Digitar código',
              style: GoogleFonts.inter(
                color: AppColors.amareloVale,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- ABA 1: VISÃO AR (CÂMERA DE REALIDADE AUMENTADA) ---
  Widget _buildArTab(BuildContext context) {
    final bool isUnlocked = controller.hasAr;
    final targetLat = controller.targetLatitude;
    final targetLng = controller.targetLongitude;

    if (targetLat == null || targetLng == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const FaIcon(
              FontAwesomeIcons.eye,
              color: AppColors.cinzaMedio,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              'Coordenadas Não Requeridas',
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Utilize a aba principal para validar este enigma.',
              style: GoogleFonts.poppins(
                color: AppColors.cinzaMedio,
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (!isUnlocked) {
      return _buildLockedToolCard(
        context: context,
        key: const ValueKey('ar_tab_locked'),
        title: 'VISÃO DE REALIDADE AUMENTADA',
        icon: FontAwesomeIcons.eye,
        accentColor: AppColors.amareloVale,
        description:
            'Projeta sobre sua câmera ao vivo a distância e a direção exatas do ponto.',
        price: controller.arPrice,
        toolKey: 'ar',
      );
    }

    return ArLensWidget(
      targetLatitude: targetLat,
      targetLongitude: targetLng,
      durationSeconds: controller.arRemainingSeconds,
      targets: controller.targets,
      enableToolTimer: controller.enableToolTimer,
      isCompact: true,
      onTick: controller.updateArRemainingSeconds,
      onTimeUp: () => controller.onArTimeUp(context),
      onExpand: () => EnigmaDialogs.openArExpanded(
        context,
        latitude: targetLat,
        longitude: targetLng,
        durationSeconds: controller.arRemainingSeconds,
        targets: controller.targets,
        enableToolTimer: controller.enableToolTimer,
        onTick: controller.updateArRemainingSeconds,
        onTimeUp: () => controller.onArTimeUp(context),
      ),
    );
  }

  // --- ABA 2: RADAR MÍSTICO (SONAR 360°) ---
  Widget _buildRadarTab(BuildContext context) {
    final bool isUnlocked = controller.hasRadar;
    final targetLat = controller.targetLatitude;
    final targetLng = controller.targetLongitude;

    if (targetLat == null || targetLng == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const FaIcon(
              FontAwesomeIcons.satelliteDish,
              color: AppColors.cinzaMedio,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              'Coordenadas Não Requeridas',
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Utilize a aba Lente QR para validar este enigma.',
              style: GoogleFonts.inter(
                color: AppColors.cinzaMedio,
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (!isUnlocked) {
      return _buildLockedToolCard(
        context: context,
        key: const ValueKey('radar_tab_locked'),
        title: 'RADAR MÍSTICO DE RELÍQUIAS',
        icon: FontAwesomeIcons.satelliteDish,
        accentColor: AppColors.verdeVale,
        description:
            'Ativa a varredura contínua de ondas e pulso de sonar para detectar a aproximação e o eco da relíquia.',
        price: controller.currentEnigma.radarPrice,
        toolKey: 'radar',
      );
    }

    return RadarWidget(
      targetLatitude: targetLat,
      targetLongitude: targetLng,
      initialDistance: controller.distance,
      targets: controller.targets,
      remainingSeconds: controller.radarRemainingSeconds,
      enableToolTimer: controller.enableToolTimer,
      onTick: controller.updateRadarRemainingSeconds,
      onTimeUp: () => controller.onRadarTimeUp(context),
      isCompact: true,
      onExpand: () => EnigmaDialogs.openRadarExpanded(
        context,
        latitude: targetLat,
        longitude: targetLng,
        initialDistance: controller.distance,
        targets: controller.targets,
        remainingSeconds: controller.radarRemainingSeconds,
        enableToolTimer: controller.enableToolTimer,
        onTick: controller.updateRadarRemainingSeconds,
        onTimeUp: () => controller.onRadarTimeUp(context),
      ),
    );
  }

  // --- ABA 3: MAPA DA EXPEDIÇÃO ---
  Widget _buildMapTab(BuildContext context) {
    final bool isUnlocked = controller.hasMap;
    final targetLat = controller.targetLatitude;
    final targetLng = controller.targetLongitude;

    if (targetLat == null || targetLng == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const FaIcon(
              FontAwesomeIcons.mapLocationDot,
              color: AppColors.cinzaMedio,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              'Mapa Não Requerido',
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Utilize a aba Lente QR para validar este enigma.',
              style: GoogleFonts.inter(
                color: AppColors.cinzaMedio,
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (!isUnlocked) {
      return _buildLockedToolCard(
        context: context,
        key: const ValueKey('map_tab_locked'),
        title: 'MAPA ANTIGO DA EXPEDIÇÃO',
        icon: FontAwesomeIcons.mapLocationDot,
        accentColor: AppColors.verdeVale,
        description:
            'Revela o perímetro geográfico com o raio estimado das ruínas onde a relíquia repousa.',
        price: controller.currentEnigma.mapPrice,
        toolKey: 'map',
      );
    }

    return MapRadiusWidget(
      destinationLatitude: targetLat,
      destinationLongitude: targetLng,
      targets: controller.targets,
      remainingSeconds: controller.mapRemainingSeconds,
      enableToolTimer: controller.enableToolTimer,
      isCompact: true,
      onExpand: () => EnigmaDialogs.openMapExpanded(
        context,
        latitude: targetLat,
        longitude: targetLng,
        targets: controller.targets,
        remainingSeconds: controller.mapRemainingSeconds,
        enableToolTimer: controller.enableToolTimer,
      ),
    );
  }

  // --- CARD DE INSTRUMENTO BLOQUEADO (LIMPO E COMPACTO) ---
  Widget _buildLockedToolCard({
    required BuildContext context,
    Key? key,
    required String title,
    required dynamic icon,
    required Color accentColor,
    required String description,
    required double price,
    required String toolKey,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F171B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          FaIcon(icon, color: accentColor, size: 24),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: GoogleFonts.poppins(
              color: AppColors.cinzaMedio,
              fontSize: 11,
              height: 1.3,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: controller.isLoading
                ? null
                : () async {
                    final bool? confirmed =
                        await EnigmaDialogs.showPurchaseConfirmation(
                          context,
                          cost: price,
                          type: title,
                        );
                    if (confirmed == true && context.mounted) {
                      controller.handleToolPurchase(toolKey, context);
                    }
                  },
            icon: const FaIcon(
              FontAwesomeIcons.lockOpen,
              size: 11,
              color: Colors.black,
            ),
            label: Text(
              'DESBLOQUEAR (R\$ ${price.toInt()})',
              style: GoogleFonts.cinzel(
                color: Colors.black,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
