import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:oenigma/core/models/banner_model.dart';
import 'package:oenigma/core/widgets/banner_card_widget.dart';
import 'package:oenigma/core/utils/app_colors.dart';

class HomeBannerCarousel extends StatefulWidget {
  final bool isCompact;
  final double compactHeight;
  final List<BannerModel>? initialBanners;

  const HomeBannerCarousel({
    super.key,
    this.isCompact = true,
    this.compactHeight = 144.0,
    this.initialBanners,
  });

  @override
  State<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<HomeBannerCarousel> {
  int _currentCarouselIndex = 0;
  late Future<List<BannerModel>> _bannersFuture;

  @override
  void initState() {
    super.initState();
    _loadBanners();
  }

  void _loadBanners() {
    if (widget.initialBanners != null) {
      _bannersFuture = Future.value(widget.initialBanners!);
      return;
    }
    _bannersFuture = _fetchBanners();
  }

  Future<List<BannerModel>> _fetchBanners() async {
    try {
      final query = QueryBuilder<ParseObject>(ParseObject('Banner'))
        ..orderByAscending('order');

      final response = await query.query();

      if (response.success && response.results != null) {
        final list = response.results as List<ParseObject>;
        return list
            .map((doc) => BannerModel.fromParse(doc))
            .where((banner) => banner.isActive)
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> _handleBannerTap(BannerModel banner) async {
    final trimmed = banner.actionUrl.trim();
    if (trimmed.isNotEmpty) {
      try {
        final Uri? url = Uri.tryParse(trimmed);
        if (url != null && (url.scheme == 'http' || url.scheme == 'https')) {
          if (await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
            return;
          }
        }
      } catch (_) {}
    }

    if (widget.isCompact && mounted) {
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BannerCardWidget(
                banner: banner,
                height: 175,
                onTap: () {
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildCompactBannerStrip(
    BannerModel banner, {
    required int totalCount,
  }) {
    final tagIconData = BannerModel.getIconData(banner.tagIcon);
    final bgIconData = BannerModel.getIconData(banner.bgIcon);
    final bool hasImage = banner.imageUrl.trim().isNotEmpty;
    final String headline = banner.title.trim().isNotEmpty
        ? banner.title.trim()
        : (banner.description.trim().isNotEmpty
            ? banner.description.trim()
            : 'Novidade da Expedição');
    final String kicker = banner.tagText.trim().isNotEmpty
        ? banner.tagText.trim().toUpperCase()
        : (banner.buttonText.trim().isNotEmpty
            ? banner.buttonText.trim().toUpperCase()
            : 'DESTAQUE VALE');

    return GestureDetector(
      onTap: () => _handleBannerTap(banner),
      child: Container(
        height: widget.compactHeight,
        decoration: BoxDecoration(
          gradient: banner.isImageOnly ? null : banner.gradient,
          color: banner.isImageOnly ? const Color(0xFF131D24) : null,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.verdeVale.withValues(alpha: 0.4),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (banner.isImageOnly && hasImage)
                CachedNetworkImage(
                  imageUrl: BannerCardWidget.resolveImageUrl(banner.imageUrl),
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    decoration: BoxDecoration(gradient: banner.gradient),
                  ),
                ),
              if (banner.isImageOnly)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.black.withValues(alpha: 0.72),
                          Colors.black.withValues(alpha: 0.2),
                        ],
                      ),
                    ),
                  ),
                )
              else if (bgIconData != null)
                Positioned(
                  right: hasImage ? 82 : 14,
                  top: -8,
                  bottom: -8,
                  child: Center(
                    child: FaIcon(
                      bgIconData,
                      size: (widget.compactHeight * 0.65).clamp(72.0, 96.0),
                      color: Colors.white.withValues(alpha: 0.09),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.34),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.amareloVale.withValues(alpha: 0.4),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (tagIconData != null) ...[
                                  FaIcon(
                                    tagIconData,
                                    size: 9,
                                    color: AppColors.amareloVale,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: Text(
                                    kicker,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cinzel(
                                      color: AppColors.amareloVale,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            headline,
                            maxLines:
                                (widget.compactHeight < 134 &&
                                        (banner.buttonText.trim().isNotEmpty ||
                                            banner.actionUrl.trim().isNotEmpty))
                                    ? 1
                                    : 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cinzel(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                              height: 1.12,
                            ),
                          ),
                          if (banner.description.trim().isNotEmpty &&
                              banner.title.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Flexible(
                              child: Text(
                                banner.description.trim(),
                                maxLines:
                                    (banner.buttonText.trim().isNotEmpty ||
                                            banner.actionUrl.trim().isNotEmpty)
                                        ? (widget.compactHeight >= 142 ? 2 : 1)
                                        : 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: Colors.white.withValues(alpha: 0.84),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                          if (!banner.isImageOnly &&
                              (banner.buttonText.trim().isNotEmpty ||
                                  banner.actionUrl.trim().isNotEmpty)) ...[
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.amareloVale,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      banner.buttonText.trim().isNotEmpty
                                          ? banner.buttonText.trim()
                                          : 'VER',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.cinzel(
                                        color: const Color(0xFF0B1115),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  FaIcon(
                                    banner.actionUrl.trim().isNotEmpty
                                        ? FontAwesomeIcons
                                            .arrowUpRightFromSquare
                                        : FontAwesomeIcons.arrowRight,
                                    color: const Color(0xFF0B1115),
                                    size: 8.5,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!banner.isImageOnly && hasImage) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: (widget.compactHeight - 36).clamp(72.0, 108.0),
                        height: (widget.compactHeight - 36).clamp(72.0, 108.0),
                        child: CachedNetworkImage(
                          imageUrl: BannerCardWidget.resolveImageUrl(
                            banner.imageUrl,
                          ),
                          fit: BoxFit.contain,
                          errorWidget: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ] else if (bgIconData != null) ...[
                      const SizedBox(width: 58),
                    ],
                  ],
                ),
              ),
              if (totalCount > 1)
                Positioned(
                  bottom: 6,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(totalCount, (idx) {
                        final active = idx == _currentCarouselIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: active ? 12 : 5,
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            color: active
                                ? AppColors.amareloVale
                                : Colors.white.withValues(alpha: 0.45),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<BannerModel>>(
      future: _bannersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }

        final banners = snapshot.data ?? [];
        if (banners.isEmpty) {
          return const SizedBox.shrink();
        }

        final bool hasMultipleBanners = banners.length > 1;

        if (widget.isCompact) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
            child: CarouselSlider(
              options: CarouselOptions(
                height: widget.compactHeight,
                autoPlay: hasMultipleBanners,
                autoPlayInterval: const Duration(seconds: 4),
                enlargeCenterPage: false,
                viewportFraction: 1.0,
                enableInfiniteScroll: hasMultipleBanners,
                onPageChanged: (index, reason) {
                  setState(() {
                    _currentCarouselIndex = index;
                  });
                },
              ),
              items: banners
                  .map(
                    (banner) => _buildCompactBannerStrip(
                      banner,
                      totalCount: banners.length,
                    ),
                  )
                  .toList(),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CarouselSlider(
                options: CarouselOptions(
                  height: 155.0,
                  autoPlay: hasMultipleBanners,
                  autoPlayInterval: const Duration(seconds: 4),
                  enlargeCenterPage: false,
                  viewportFraction: 1.0,
                  enableInfiniteScroll: hasMultipleBanners,
                  onPageChanged: (index, reason) {
                    setState(() {
                      _currentCarouselIndex = index;
                    });
                  },
                ),
                items: banners.map((banner) {
                  return BannerCardWidget(
                    banner: banner,
                    onTap: () => _handleBannerTap(banner),
                  );
                }).toList(),
              ),
              if (hasMultipleBanners) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: banners.asMap().entries.map((entry) {
                    final isSelected = _currentCarouselIndex == entry.key;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: isSelected ? 20.0 : 6.0,
                      height: 6.0,
                      margin: const EdgeInsets.symmetric(horizontal: 3.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: isSelected
                            ? AppColors.verdeVale
                            : AppColors.cinzaBorda,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
