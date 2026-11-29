import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/core/utils/app_colors.dart';

enum LogoSize { compact, medium, large, hero }

/// Logo Oficial Vetorial e Moderna do Ecossistema Dropa (Admin e Studio)
/// Criada sob medida com bússola tática estelar, anéis holográficos e tipografia premium.
class OEnigmaAdminLogo extends StatelessWidget {
  final LogoSize size;
  final bool isVertical;
  final bool showBadge;
  final String? customSubtitle;
  final String badgeLabel;

  const OEnigmaAdminLogo({
    super.key,
    this.size = LogoSize.large,
    this.isVertical = false,
    this.showBadge = true,
    this.customSubtitle,
    this.badgeLabel = 'ADMIN',
  });

  @override
  Widget build(BuildContext context) {
    final double emblemSize = switch (size) {
      LogoSize.compact => 36.0,
      LogoSize.medium => 48.0,
      LogoSize.large => 64.0,
      LogoSize.hero => 88.0,
    };

    final double titleFontSize = switch (size) {
      LogoSize.compact => 15.0,
      LogoSize.medium => 18.0,
      LogoSize.large => 22.0,
      LogoSize.hero => 28.0,
    };

    final double subtitleFontSize = switch (size) {
      LogoSize.compact => 9.0,
      LogoSize.medium => 10.0,
      LogoSize.large => 11.0,
      LogoSize.hero => 12.0,
    };

    final String defaultSubtitle = switch (size) {
      LogoSize.compact => 'PAINEL DE GESTÃO',
      LogoSize.medium => 'CENTRAL DE COMANDO',
      _ => 'CENTRAL DE COMANDO & GESTÃO',
    };

    final double subtitleLetterSpacing = switch (size) {
      LogoSize.compact => 0.8,
      LogoSize.medium => 1.2,
      _ => 1.8,
    };

    final emblemWidget = _OEnigmaEmblem(size: emblemSize);

    final typographyWidget = Column(
      crossAxisAlignment:
          isVertical ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: isVertical ? Alignment.center : Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'DROPA',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: titleFontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: size == LogoSize.compact ? 1.0 : 1.5,
                ),
              ),
              if (showBadge) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.amareloVale.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppColors.amareloVale.withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    badgeLabel,
                    style: GoogleFonts.poppins(
                      color: AppColors.amareloVale,
                      fontSize: subtitleFontSize + 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: isVertical ? Alignment.center : Alignment.centerLeft,
          child: Text(
            customSubtitle ?? defaultSubtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: AppColors.cinzaMedio,
              fontSize: subtitleFontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: subtitleLetterSpacing,
            ),
          ),
        ),
        if (showBadge && size == LogoSize.hero) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.verdeVale.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.verdeVale.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.verdeVale,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Terminal Seguro • v2.0',
                  style: GoogleFonts.inter(
                    color: AppColors.verdeVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    if (isVertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          emblemWidget,
          SizedBox(height: size == LogoSize.hero ? 18 : 12),
          typographyWidget,
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        emblemWidget,
        const SizedBox(width: 10),
        Flexible(child: typographyWidget),
      ],
    );
  }
}

/// Emblema tático estelar desenhado via CustomPainter (100% vetorial e nítido)
class _OEnigmaEmblem extends StatelessWidget {
  final double size;

  const _OEnigmaEmblem({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.verdeVale.withValues(alpha: 0.35),
            blurRadius: size * 0.35,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: AppColors.amareloVale.withValues(alpha: 0.20),
            blurRadius: size * 0.2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/compass_icon.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

