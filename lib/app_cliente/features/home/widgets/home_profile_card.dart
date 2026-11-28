import 'package:flutter/material.dart';
import 'package:oenigma/core/models/user_wallet_model.dart';
import 'package:oenigma/core/models/event_model.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeProfileCard extends StatelessWidget {
  final Map<String, dynamic> playerData;
  final UserWalletModel wallet;
  final List<EventModel> events;
  final List<dynamic> allPlayers;
  final VoidCallback? onAddBalanceTap;
  final VoidCallback? onRefreshTap;

  const HomeProfileCard({
    super.key,
    required this.playerData,
    required this.wallet,
    required this.events,
    required this.allPlayers,
    this.onAddBalanceTap,
    this.onRefreshTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isGuest = wallet.objectId == 'visitante';
    final String firstName = wallet.name.split(' ').first;
    final String rankBadge = isGuest
        ? 'MODO VISITANTE'
        : 'RANK #${wallet.lastEventRank ?? '-'}';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0B1115),
                    border: Border.all(
                      color: AppColors.verdeVale.withValues(alpha: 0.65),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.verdeVale.withValues(alpha: 0.16),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Center(
                    child: wallet.photoURL != null && wallet.photoURL!.isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              wallet.photoURL!,
                              width: 34,
                              height: 34,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const FaIcon(
                                FontAwesomeIcons.solidUser,
                                color: AppColors.verdeVale,
                                size: 14,
                              ),
                            ),
                          )
                        : const FaIcon(
                            FontAwesomeIcons.solidUser,
                            color: AppColors.verdeVale,
                            size: 14,
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        firstName.isNotEmpty ? firstName : 'Visitante',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B1115),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: wallet.lastEventRank != null && !isGuest
                                ? AppColors.amareloVale.withValues(alpha: 0.4)
                                : const Color(0xFF1E3A45),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FaIcon(
                              isGuest
                                  ? FontAwesomeIcons.userSecret
                                  : FontAwesomeIcons.trophy,
                              size: 9,
                              color: wallet.lastEventRank != null && !isGuest
                                  ? AppColors.amareloVale
                                  : AppColors.cinzaMedio,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              rankBadge,
                              style: GoogleFonts.orbitron(
                                color: wallet.lastEventRank != null && !isGuest
                                    ? AppColors.amareloVale
                                    : AppColors.cinzaMedio,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onAddBalanceTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1115),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.amareloVale.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'R\$ ${wallet.balance.toStringAsFixed(2).replaceAll('.', ',')}',
                    style: GoogleFonts.orbitron(
                      color: AppColors.amareloVale,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (onAddBalanceTap != null) ...[
                    const SizedBox(width: 7),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: AppColors.verdeVale.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: AppColors.verdeVale.withValues(alpha: 0.7),
                          width: 1,
                        ),
                      ),
                      child: const Center(
                        child: FaIcon(
                          FontAwesomeIcons.plus,
                          color: Colors.white,
                          size: 10,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (onRefreshTap != null) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onRefreshTap,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1115),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: const Color(0xFF1E3A45),
                    width: 1,
                  ),
                ),
                child: const Center(
                  child: FaIcon(
                    FontAwesomeIcons.arrowsRotate,
                    color: AppColors.cinzaMedio,
                    size: 12,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
