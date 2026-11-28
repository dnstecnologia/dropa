import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/core/utils/app_colors.dart';

class EventsSectionHeader extends StatelessWidget {
  final VoidCallback? onToggleSearch;
  final bool isSearchOpen;
  final bool hasActiveFilter;

  const EventsSectionHeader({
    super.key,
    this.onToggleSearch,
    this.isSearchOpen = false,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    final isHighlighted = isSearchOpen || hasActiveFilter;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.amareloVale.withValues(alpha: 0.15),
              ),
              child: const FaIcon(
                FontAwesomeIcons.gem,
                size: 10,
                color: AppColors.amareloVale,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                "ESCOLHA SUA EXPEDIÇÃO",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cinzel(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (onToggleSearch != null) ...[
              const SizedBox(width: 10),
              GestureDetector(
                onTap: onToggleSearch,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isHighlighted
                        ? AppColors.verdeVale.withValues(alpha: 0.2)
                        : const Color(0xFF131D24),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isHighlighted
                          ? AppColors.verdeVale
                          : Colors.white.withValues(alpha: 0.12),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: FaIcon(
                      isSearchOpen
                          ? FontAwesomeIcons.xmark
                          : FontAwesomeIcons.magnifyingGlass,
                      size: 12,
                      color: isHighlighted
                          ? AppColors.verdeVale
                          : AppColors.amareloVale,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),

      ],
    );
  }
}
