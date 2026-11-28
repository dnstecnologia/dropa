import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Paleta de superfícies do padrão visual da página Enigma.
class EnigmaStudioTokens {
  EnigmaStudioTokens._();

  static const Color bg = Color(0xFF0B1115);
  static const Color surface = Color(0xFF131D24);
  static const Color surfaceDeep = Color(0xFF0F171B);
  static const Color border = Color(0xFF1E3A45);
  static const Color mutedText = Color(0xFF91A3AE);
}

/// Fundo tático padrão Enigma com esferas de luz ambiental Verde-Vale e Amarelo-Vale.
class StudioScaffold extends StatelessWidget {
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  const StudioScaffold({
    super.key,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EnigmaStudioTokens.bg,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      body: Stack(
        children: [
          Positioned(
            top: -50,
            right: -50,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.verdeVale.withValues(alpha: 0.10),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -50,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.amareloVale.withValues(alpha: 0.08),
                ),
              ),
            ),
          ),
          body,
        ],
      ),
    );
  }
}

/// Cabeçalho translúcido padrão Enigma (`BackdropFilter` + pill de contexto + botões circulares).
class StudioGlassHeader extends StatelessWidget {
  final String title;
  final String? badgeLabel;
  final FaIconData? badgeIcon;
  final Color badgeColor;
  final bool showBackButton;
  final VoidCallback? onBack;
  final Widget? trailing;

  const StudioGlassHeader({
    super.key,
    required this.title,
    this.badgeLabel,
    this.badgeIcon,
    this.badgeColor = AppColors.amareloVale,
    this.showBackButton = true,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = showBackButton && Navigator.canPop(context);

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: EnigmaStudioTokens.bg.withValues(alpha: 0.90),
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1.0,
              ),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                if (canPop)
                  StudioCircleIconButton(
                    icon: FontAwesomeIcons.chevronLeft,
                    onTap: onBack ?? () => Navigator.of(context).pop(),
                  )
                else
                  const SizedBox(width: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (badgeLabel != null) ...[
                        StudioPill(
                          label: badgeLabel!,
                          icon: badgeIcon ?? FontAwesomeIcons.compass,
                          color: badgeColor,
                          fontSize: 9,
                        ),
                        const SizedBox(height: 4),
                      ],
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title.toUpperCase(),
                          textAlign: TextAlign.center,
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
                const SizedBox(width: 12),
                trailing ?? const SizedBox(width: 38),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botão circular discreto (38x38) usado na barra superior da página Enigma.
class StudioCircleIconButton extends StatelessWidget {
  final FaIconData icon;
  final VoidCallback onTap;
  final Color iconColor;
  final Color? borderColor;
  final String? tooltip;

  const StudioCircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.iconColor = Colors.white,
    this.borderColor,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: EnigmaStudioTokens.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor ?? Colors.white.withValues(alpha: 0.12),
            width: 1.2,
          ),
        ),
        child: Center(
          child: FaIcon(icon, color: iconColor, size: 13),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Card padrão Enigma (`#131D24`, borda `#1E3A45`, raio 20 e sombra suave).
class StudioCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;

  const StudioCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.borderColor,
    this.borderWidth = 1.2,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: EnigmaStudioTokens.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor ?? EnigmaStudioTokens.border,
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Material(
          color: Colors.transparent,
          child: onTap != null
              ? InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onTap!();
                  },
                  splashColor: AppColors.verdeVale.withValues(alpha: 0.12),
                  child: Padding(padding: padding, child: child),
                )
              : Padding(padding: padding, child: child),
        ),
      ),
    );

    return content;
  }
}

/// Selo / Pill estilizado com fonte Cinzel e ícone FontAwesome.
class StudioPill extends StatelessWidget {
  final String label;
  final FaIconData? icon;
  final Color color;
  final double fontSize;
  final bool useOrbitron;

  const StudioPill({
    super.key,
    required this.label,
    this.icon,
    this.color = AppColors.verdeVale,
    this.fontSize = 9.5,
    this.useOrbitron = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.40),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            FaIcon(icon!, size: fontSize + 0.5, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label.toUpperCase(),
            style: useOrbitron
                ? GoogleFonts.orbitron(
                    color: color,
                    fontSize: fontSize,
                    fontWeight: FontWeight.bold,
                  )
                : GoogleFonts.cinzel(
                    color: color,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Ícone circular com brilho translúcido usado nos cards de Enigma.
class StudioIconBadge extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final double size;
  final double iconSize;

  const StudioIconBadge({
    super.key,
    required this.icon,
    this.color = AppColors.amareloVale,
    this.size = 36,
    this.iconSize = 15,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Center(
        child: FaIcon(icon, color: color, size: iconSize),
      ),
    );
  }
}

/// Título de seção padrão Enigma (`FaIcon` + `Cinzel` uppercase + contador opcional).
class StudioSectionTitle extends StatelessWidget {
  final String title;
  final FaIconData icon;
  final Color iconColor;
  final String? trailingLabel;

  const StudioSectionTitle({
    super.key,
    required this.title,
    required this.icon,
    this.iconColor = AppColors.amareloVale,
    this.trailingLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              FaIcon(icon, color: iconColor, size: 12),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (trailingLabel != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: EnigmaStudioTokens.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Text(
              trailingLabel!,
              style: GoogleFonts.orbitron(
                color: AppColors.amareloVale,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Campo de formulário padronizado no estilo escuro tático Enigma.
class StudioTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final FaIconData? icon;
  final Color iconColor;
  final bool obscureText;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final Widget? suffixIcon;
  final bool useOrbitron;

  const StudioTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.iconColor = AppColors.verdeVale,
    this.obscureText = false,
    this.maxLines = 1,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.validator,
    this.suffixIcon,
    this.useOrbitron = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: GoogleFonts.cinzel(
            color: EnigmaStudioTokens.mutedText,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          validator: validator,
          style: useOrbitron
              ? GoogleFonts.orbitron(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                )
              : GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13.5,
                  height: 1.4,
                ),
          decoration: InputDecoration(
            filled: true,
            fillColor: EnigmaStudioTokens.surfaceDeep,
            hintText: hint,
            hintStyle: GoogleFonts.inter(
              color: Colors.white38,
              fontSize: 13,
            ),
            prefixIcon: icon != null
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: FaIcon(icon, color: iconColor, size: 15),
                  )
                : null,
            prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 20),
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: EnigmaStudioTokens.border,
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppColors.verdeVale,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppColors.danger,
                width: 1.2,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppColors.danger,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Botão primário padrão Enigma (`Cinzel` bold + ícone opcional).
class StudioPrimaryButton extends StatelessWidget {
  final String label;
  final FaIconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color backgroundColor;
  final Color foregroundColor;

  const StudioPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.isLoading = false,
    this.backgroundColor = AppColors.verdeVale,
    this.foregroundColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: ElevatedButton(
        onPressed: isLoading
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed?.call();
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          disabledBackgroundColor: backgroundColor.withValues(alpha: 0.45),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: foregroundColor,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    FaIcon(icon!, size: 14, color: foregroundColor),
                    const SizedBox(width: 9),
                  ],
                  Flexible(
                    child: Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cinzel(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 0.9,
                        color: foregroundColor,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Diálogo de confirmação no padrão Enigma.
Future<bool> showStudioConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  FaIconData icon = FontAwesomeIcons.triangleExclamation,
  Color accentColor = AppColors.danger,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: EnigmaStudioTokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: accentColor.withValues(alpha: 0.45), width: 1.3),
      ),
      title: Row(
        children: [
          StudioIconBadge(icon: icon, color: accentColor, size: 34, iconSize: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 15,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        message,
        style: GoogleFonts.inter(
          color: EnigmaStudioTokens.mutedText,
          fontSize: 13,
          height: 1.45,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(
            'CANCELAR',
            style: GoogleFonts.cinzel(
              color: EnigmaStudioTokens.mutedText,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: accentColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            confirmLabel.toUpperCase(),
            style: GoogleFonts.cinzel(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.7,
            ),
          ),
        ),
      ],
    ),
  );
  return result == true;
}

/// Snackbar estilizado no padrão Enigma.
void showStudioSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          FaIcon(
            isError ? FontAwesomeIcons.circleExclamation : FontAwesomeIcons.circleCheck,
            color: Colors.white,
            size: 15,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: isError ? AppColors.danger : AppColors.verdeVale,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
