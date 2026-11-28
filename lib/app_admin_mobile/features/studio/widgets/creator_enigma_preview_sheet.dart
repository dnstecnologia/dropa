import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Pré-visualização móvel no padrão visual exato do `EnigmaCard` ("Códice Ancestral")
/// e visualizador de QR Code para impressão/teste em campo.
class CreatorEnigmaPreviewSheet extends StatelessWidget {
  final ParseObject enigma;
  final String eventType;

  const CreatorEnigmaPreviewSheet({
    super.key,
    required this.enigma,
    required this.eventType,
  });

  static Future<void> show(
    BuildContext context, {
    required ParseObject enigma,
    required String eventType,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreatorEnigmaPreviewSheet(
        enigma: enigma,
        eventType: eventType,
      ),
    );
  }

  static Future<void> showQrCodeDialog(
    BuildContext context, {
    required String code,
    required String title,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: EnigmaStudioTokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: EnigmaStudioTokens.border, width: 1.4),
        ),
        title: Row(
          children: [
            const StudioIconBadge(
              icon: FontAwesomeIcons.qrcode,
              color: AppColors.amareloVale,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'RELÍQUIA QR CODE',
                style: GoogleFonts.cinzel(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: QrImageView(
                data: code,
                version: QrVersions.auto,
                size: 200,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title.isNotEmpty ? title : 'Enigma QR Code',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: EnigmaStudioTokens.surfaceDeep,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: EnigmaStudioTokens.border),
              ),
              child: Text(
                code,
                style: GoogleFonts.orbitron(
                  color: AppColors.amareloVale,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              Navigator.of(ctx).pop();
              showStudioSnackBar(context, 'Código copiado para a área de transferência!');
            },
            icon: const FaIcon(
              FontAwesomeIcons.copy,
              size: 13,
              color: AppColors.verdeVale,
            ),
            label: Text(
              'COPIAR CÓDIGO',
              style: GoogleFonts.cinzel(
                color: AppColors.verdeVale,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('FECHAR'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = enigma.get<String>('title') ?? '';
    final instruction =
        enigma.get<String>('instruction') ?? 'Nenhuma instrução cadastrada.';
    final type = enigma.get<String>('type') ?? 'text';
    final code = enigma.get<String>('code') ?? '';
    final imageUrl = enigma.get<String>('imageUrl') ?? '';
    final audioUrl = enigma.get<String>('audioUrl') ?? '';
    final hasCompass = enigma.get<bool>('hasAr') == true ||
        enigma.get<bool>('hasCompass') == true;
    final hasMap = enigma.get<bool>('hasMap') == true;
    final hasRadar = enigma.get<bool>('hasRadar') == true;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: EnigmaStudioTokens.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: EnigmaStudioTokens.border, width: 1.4),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Row(
              children: [
                StudioPill(
                  label: eventType == 'classic'
                      ? 'EXPEDIÇÃO CLÁSSICA'
                      : 'CAÇA AO TESOURO',
                  icon: eventType == 'classic'
                      ? FontAwesomeIcons.compass
                      : FontAwesomeIcons.gem,
                  color: eventType == 'classic'
                      ? AppColors.verdeVale
                      : AppColors.amareloVale,
                ),
                const Spacer(),
                StudioCircleIconButton(
                  icon: FontAwesomeIcons.xmark,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'PREVIEW DO JOGADOR',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cinzel(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Card Códice Ancestral (Padrão Enigma)
                  StudioCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const StudioIconBadge(
                              icon: FontAwesomeIcons.scroll,
                              color: AppColors.amareloVale,
                              size: 32,
                              iconSize: 14,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title.isNotEmpty
                                        ? title.toUpperCase()
                                        : 'CÓDICE ANCESTRAL',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cinzel(
                                      color: AppColors.amareloVale,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  Text(
                                    'Decifre o manuscrito para localizar o tesouro',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      color: AppColors.cinzaMedio,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const StudioPill(
                              label: 'RELÍQUIA',
                              icon: FontAwesomeIcons.gem,
                              color: AppColors.verdeVale,
                              fontSize: 8.5,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: EnigmaStudioTokens.surfaceDeep,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                          ),
                          child: MarkdownBody(
                            data: instruction,
                            styleSheet: MarkdownStyleSheet(
                              p: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.55,
                              ),
                              strong: GoogleFonts.inter(
                                color: AppColors.amareloVale,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        if (imageUrl.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(
                              imageUrl,
                              height: 170,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                height: 80,
                                alignment: Alignment.center,
                                color: EnigmaStudioTokens.surfaceDeep,
                                child: Text(
                                  'Imagem anexada: $imageUrl',
                                  style: GoogleFonts.inter(
                                    color: EnigmaStudioTokens.mutedText,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (audioUrl.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const StudioPill(
                            label: 'ÁUDIO ANEXADO AO CÓDICE',
                            icon: FontAwesomeIcons.headphones,
                            color: AppColors.amareloVale,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Card de Validação & Instrumentos Táticos
                  StudioCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const StudioSectionTitle(
                          title: 'Configuração Tática',
                          icon: FontAwesomeIcons.sliders,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            StudioPill(
                              label: 'TIPO: ${type.toUpperCase()}',
                              icon: FontAwesomeIcons.puzzlePiece,
                              color: AppColors.verdeVale,
                            ),
                            if (hasCompass)
                              const StudioPill(
                                label: 'VISÃO AR',
                                icon: FontAwesomeIcons.eye,
                                color: AppColors.amareloVale,
                              ),
                            if (hasMap)
                              const StudioPill(
                                label: 'MAPA',
                                icon: FontAwesomeIcons.mapLocationDot,
                                color: AppColors.amareloVale,
                              ),
                            if (hasRadar)
                              const StudioPill(
                                label: 'RADAR',
                                icon: FontAwesomeIcons.satelliteDish,
                                color: AppColors.amareloVale,
                              ),
                          ],
                        ),
                        if (code.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: EnigmaStudioTokens.surfaceDeep,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: EnigmaStudioTokens.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                const FaIcon(
                                  FontAwesomeIcons.key,
                                  color: AppColors.amareloVale,
                                  size: 13,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Resposta / Alvo: $code',
                                    style: GoogleFonts.orbitron(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
