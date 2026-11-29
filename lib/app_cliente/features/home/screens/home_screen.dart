import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/core/models/user_wallet_model.dart';
import 'package:oenigma/core/models/event_model.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/app_cliente/features/auth/screens/login_screen.dart';
import 'package:oenigma/app_cliente/features/event/services/event_quick_navigator.dart';
import 'package:oenigma/app_cliente/features/event/widgets/event_card.dart';
import 'package:oenigma/app_cliente/features/home/providers/home_events_provider.dart';
import 'package:oenigma/app_cliente/features/wallet/widgets/wallet_credit_options_sheet.dart';
import '../widgets/home_profile_card.dart';
import '../widgets/home_banner_carousel.dart';
import '../widgets/events_section_header.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:carousel_slider/carousel_slider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all';
  int _currentCarouselIndex = 0;

  static const _filterOptions = <({String id, String label, FaIconData icon})>[
    (id: 'all', label: 'TODOS', icon: FontAwesomeIcons.compass),
    (id: 'free', label: 'GRÁTIS', icon: FontAwesomeIcons.gift),
    (id: 'classic', label: 'CLÁSSICO', icon: FontAwesomeIcons.trophy),
    (id: 'find_and_win', label: 'ACHE & GANHE', icon: FontAwesomeIcons.boxOpen),
  ];

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _reloadData() async {
    HapticFeedback.lightImpact();
    return await ref.refresh(homeEventsProvider.future);
  }

  void _handleAddBalanceTap(UserWalletModel walletData) {
    HapticFeedback.lightImpact();
    if (walletData.objectId == 'visitante') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreditOptionsSheet(
        wallet: walletData,
        onPaymentSuccess: () {
          if (mounted) {
            _reloadData();
          }
        },
      ),
    );
  }

  void _clearDiscoveryFilters() {
    HapticFeedback.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedFilter = 'all';
      _currentCarouselIndex = 0;
    });
  }

  void _openDiscoveryFilterSheet() {
    HapticFeedback.selectionClick();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final hasAnyFilter =
                _selectedFilter != 'all' || _searchQuery.isNotEmpty;

            return Container(
              decoration: BoxDecoration(
                color: const Color(0xFF131D24),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
                border: Border.all(
                  color: const Color(0xFF1E3A45),
                  width: 1.2,
                ),
              ),
              padding: EdgeInsets.fromLTRB(20, 14, 20, 22 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.sliders,
                          color: AppColors.amareloVale,
                          size: 14,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'FILTRAR EXPEDIÇÕES',
                            style: GoogleFonts.cinzel(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        if (hasAnyFilter)
                          TextButton(
                            onPressed: () {
                              _clearDiscoveryFilters();
                              setModalState(() {});
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'LIMPAR',
                              style: GoogleFonts.cinzel(
                                color: AppColors.amareloVale,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1115),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF1E3A45),
                          width: 1.1,
                        ),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value.trim().toLowerCase();
                            _currentCarouselIndex = 0;
                          });
                          setModalState(() {});
                        },
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 13.5,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Buscar por nome, cidade ou criador...',
                          hintStyle: GoogleFonts.inter(
                            color: AppColors.cinzaMedio,
                            fontSize: 12.5,
                          ),
                          prefixIcon: const Padding(
                            padding: EdgeInsets.all(13),
                            child: FaIcon(
                              FontAwesomeIcons.magnifyingGlass,
                              color: AppColors.amareloVale,
                              size: 13,
                            ),
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchQuery = '';
                                      _currentCarouselIndex = 0;
                                    });
                                    setModalState(() {});
                                  },
                                  icon: const FaIcon(
                                    FontAwesomeIcons.xmark,
                                    color: AppColors.cinzaMedio,
                                    size: 13,
                                  ),
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'MODALIDADE',
                      style: GoogleFonts.cinzel(
                        color: AppColors.cinzaMedio,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _filterOptions.map((f) {
                        final isSelected = _selectedFilter == f.id;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              _selectedFilter = f.id;
                              _currentCarouselIndex = 0;
                            });
                            setModalState(() {});
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.verdeVale.withValues(alpha: 0.22)
                                  : const Color(0xFF0B1115),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.verdeVale
                                    : const Color(0xFF1E3A45),
                                width: 1.1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FaIcon(
                                  f.icon,
                                  size: 11,
                                  color: isSelected
                                      ? AppColors.verdeVale
                                      : AppColors.cinzaMedio,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  f.label,
                                  style: GoogleFonts.cinzel(
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.cinzaMedio,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.pop(sheetCtx);
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: AppColors.gradienteVerdeVale,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            'VER EXPEDIÇÕES',
                            style: GoogleFonts.cinzel(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ),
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
  }

  ({EventModel event, Map<String, dynamic> progress})? _findContinueMission(
    List<EventModel> events,
    Map<String, dynamic> playerData,
  ) {
    final eventsProgress = playerData['events'];
    if (eventsProgress is! Map) return null;

    for (final ev in events) {
      if (ev.status != 'open') continue;
      final rawProg = eventsProgress[ev.id];
      if (rawProg is Map && rawProg['isCompleted'] != true) {
        return (
          event: ev,
          progress: Map<String, dynamic>.from(rawProg),
        );
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final homeDataAsync = ref.watch(homeEventsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: homeDataAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.verdeVale),
          ),
          error: (error, stack) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FaIcon(
                  FontAwesomeIcons.circleExclamation,
                  size: 44,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 16),
                Text(
                  'ERRO AO CARREGAR DADOS',
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Text(
                    '$error',
                    style: GoogleFonts.inter(
                      color: AppColors.cinzaMedio,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _reloadData,
                  icon: const FaIcon(
                    FontAwesomeIcons.rotateRight,
                    color: Colors.white,
                    size: 14,
                  ),
                  label: Text(
                    "TENTAR NOVAMENTE",
                    style: GoogleFonts.cinzel(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.8,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.verdeVale,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(
                        color: Color(0xFF1E3A45),
                        width: 1.2,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          data: (data) {
            final List<EventModel> events = (data['events'] as List)
                .map((e) => EventModel.fromMap(Map<String, dynamic>.from(e)))
                .toList();
            final UserWalletModel walletData = UserWalletModel.fromMap(
              Map<String, dynamic>.from(data['walletData']),
            );
            final Map<String, dynamic> playerData = data['playerData'] != null
                ? Map<String, dynamic>.from(data['playerData'])
                : {};
            final List<dynamic> allPlayers = data['allPlayers'] ?? [];
            final continueMission = _findContinueMission(events, playerData);
            final bool hasActiveFilters =
                _selectedFilter != 'all' || _searchQuery.isNotEmpty;

            _fadeController.forward();

            return LayoutBuilder(
              builder: (context, viewportConstraints) {
                final bool useFallbackScroll =
                    viewportConstraints.maxHeight < 490;
                final double reservedExtra =
                    (continueMission != null ? 36.0 : 0.0) +
                    (hasActiveFilters ? 24.0 : 0.0);
                final double bannerHeight =
                    ((viewportConstraints.maxHeight - reservedExtra) * 0.215)
                        .clamp(124.0, 152.0);

                final headerSection = FadeTransition(
                  opacity: _fadeAnimation,
                  child: HomeProfileCard(
                    playerData: playerData,
                    wallet: walletData,
                    events: events,
                    allPlayers: allPlayers,
                    onAddBalanceTap: () => _handleAddBalanceTap(walletData),
                    onRefreshTap: _reloadData,
                  ),
                );

                final bannerSection = FadeTransition(
                  opacity: _fadeAnimation,
                  child: HomeBannerCarousel(
                    isCompact: true,
                    compactHeight: bannerHeight,
                  ),
                );

                final continueMissionStrip = continueMission != null
                    ? FadeTransition(
                        opacity: _fadeAnimation,
                        child: _buildContinueMissionCard(
                          continueMission.event,
                          continueMission.progress,
                          playerData,
                          context,
                        ),
                      )
                    : const SizedBox.shrink();

                final sectionHeader = FadeTransition(
                  opacity: _fadeAnimation,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 3.0, 16.0, 2.0),
                    child: EventsSectionHeader(
                      hasActiveFilter: hasActiveFilters,
                      onToggleSearch: _openDiscoveryFilterSheet,
                    ),
                  ),
                );

                final activeFilterPill = hasActiveFilters
                    ? _buildActiveFilterChip()
                    : const SizedBox.shrink();

                if (useFallbackScroll) {
                  return RefreshIndicator(
                    onRefresh: _reloadData,
                    color: AppColors.verdeVale,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: viewportConstraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            headerSection,
                            bannerSection,
                            continueMissionStrip,
                            sectionHeader,
                            activeFilterPill,
                            _buildEventsSection(
                              events,
                              playerData,
                              context,
                              maxAreaHeight: 310,
                              isFallbackScroll: true,
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _reloadData,
                  notificationPredicate: (notification) =>
                      notification.depth <= 1,
                  color: AppColors.verdeVale,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                      height: viewportConstraints.maxHeight,
                      child: Column(
                        children: [
                          headerSection,
                          bannerSection,
                          continueMissionStrip,
                          sectionHeader,
                          activeFilterPill,
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, carouselAreaConstraints) {
                                return _buildEventsSection(
                                  events,
                                  playerData,
                                  context,
                                  maxAreaHeight:
                                      carouselAreaConstraints.maxHeight,
                                  isFallbackScroll: false,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildActiveFilterChip() {
    String filterLabel = '';
    if (_selectedFilter != 'all') {
      for (final opt in _filterOptions) {
        if (opt.id == _selectedFilter) {
          filterLabel = opt.label;
          break;
        }
      }
    }

    final parts = <String>[
      if (filterLabel.isNotEmpty) filterLabel,
      if (_searchQuery.isNotEmpty) '"$_searchQuery"',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.verdeVale.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.verdeVale.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FaIcon(
                FontAwesomeIcons.filter,
                color: AppColors.verdeVale,
                size: 10,
              ),
              const SizedBox(width: 6),
              Text(
                'Filtro: ${parts.join(' • ')}',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _clearDiscoveryFilters,
                child: const FaIcon(
                  FontAwesomeIcons.circleXmark,
                  color: AppColors.amareloVale,
                  size: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContinueMissionCard(
    EventModel activeEvent,
    Map<String, dynamic> activeProgress,
    Map<String, dynamic> playerData,
    BuildContext context,
  ) {
    final currentPhase = activeProgress['currentPhase'] ?? 1;
    final phaseTag = activeEvent.eventType == 'classic'
        ? 'FASE $currentPhase'
        : 'BAÚS LIVRES';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 3),
      child: GestureDetector(
        onTap: () async {
          HapticFeedback.lightImpact();
          await EventQuickNavigator.openFromHome(
            context,
            ref,
            event: activeEvent,
            playerData: playerData,
            onReturn: () {
              if (mounted) _reloadData();
            },
          );
        },
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF131D24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.verdeVale.withValues(alpha: 0.55),
              width: 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppColors.verdeVale.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: FaIcon(
                    FontAwesomeIcons.compass,
                    color: AppColors.verdeVale,
                    size: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.verdeVale.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  phaseTag,
                  style: GoogleFonts.orbitron(
                    color: AppColors.verdeVale,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  activeEvent.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.verdeVale,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'JOGAR',
                      style: GoogleFonts.cinzel(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const FaIcon(
                      FontAwesomeIcons.play,
                      color: Colors.white,
                      size: 8,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventsSection(
    List<EventModel> events,
    Map<String, dynamic> playerData,
    BuildContext context, {
    required double maxAreaHeight,
    required bool isFallbackScroll,
  }) {
    final filteredEvents = events.where((e) {
      if (_selectedFilter == 'free' && e.price > 0) return false;
      if (_selectedFilter == 'classic' && e.eventType != 'classic') {
        return false;
      }
      if (_selectedFilter == 'find_and_win' && e.eventType != 'find_and_win') {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final haystack = '${e.name} ${e.location} ${e.creatorName ?? ''}'
            .toLowerCase();
        if (!haystack.contains(_searchQuery)) return false;
      }
      return true;
    }).toList();

    if (filteredEvents.isEmpty) {
      final hasFilters = _searchQuery.isNotEmpty || _selectedFilter != 'all';
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF131D24),
                    border: Border.all(
                      color: const Color(0xFF1E3A45),
                      width: 1.2,
                    ),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.calendarXmark,
                    size: 32,
                    color: AppColors.cinzaMedio,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  hasFilters
                      ? 'NENHUMA EXPEDIÇÃO ENCONTRADA'
                      : 'NENHUM EVENTO ATIVO',
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  hasFilters
                      ? 'Tente outro termo de busca ou remova os filtros ativos.'
                      : 'Fique atento, novas caçadas serão liberadas em breve!',
                  style: GoogleFonts.inter(
                    color: AppColors.cinzaMedio,
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (hasFilters) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _clearDiscoveryFilters,
                    icon: const FaIcon(
                      FontAwesomeIcons.rotateLeft,
                      size: 12,
                      color: AppColors.amareloVale,
                    ),
                    label: Text(
                      'LIMPAR FILTROS',
                      style: GoogleFonts.cinzel(
                        color: AppColors.amareloVale,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.amareloVale),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    // Mais de 3 eventos -> Grade 2x2 exibindo os 4 primeiros completos antes da rolagem
    if (filteredEvents.length > 3) {
      const double verticalGridPad = 8.0; // top: 2 + bottom: 6
      const double rowSpacing = 8.0;
      final double rowHeight = ((maxAreaHeight - verticalGridPad - rowSpacing) / 2)
          .clamp(112.0, 210.0);

      return GridView.builder(
        key: ValueKey(
          'events_grid_${_selectedFilter}_${_searchQuery}_${filteredEvents.length}',
        ),
        shrinkWrap: isFallbackScroll,
        physics: isFallbackScroll
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
        itemCount: filteredEvents.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: rowSpacing,
          mainAxisExtent: rowHeight,
        ),
        itemBuilder: (context, index) {
          return FadeTransition(
            opacity: _fadeAnimation,
            child: EventCard(
              event: filteredEvents[index],
              playerData: playerData,
              onReturn: _reloadData,
              isGridCompact: true,
            ),
          );
        },
      );
    }

    final safeIndex = _currentCarouselIndex.clamp(0, filteredEvents.length - 1);
    final bool showDots = filteredEvents.length > 1;
    final double dotsReservedHeight = showDots ? 30.0 : 8.0;
    final double cardHeight = (maxAreaHeight - dotsReservedHeight).clamp(
      174.0,
      306.0,
    );

    return StatefulBuilder(
      builder: (context, setStateCarousel) {
        final activeDot = _currentCarouselIndex.clamp(
          0,
          filteredEvents.length - 1,
        );

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.max,
          children: [
            CarouselSlider(
              key: ValueKey(
                'events_${_selectedFilter}_${_searchQuery}_${filteredEvents.length}',
              ),
              options: CarouselOptions(
                height: cardHeight,
                initialPage: safeIndex,
                viewportFraction: 1.0,
                enlargeCenterPage: false,
                enableInfiniteScroll: filteredEvents.length > 1,
                onPageChanged: (index, reason) {
                  setStateCarousel(() {
                    _currentCarouselIndex = index;
                  });
                },
              ),
              items: filteredEvents.map((e) {
                return Builder(
                  builder: (BuildContext context) {
                    return FadeTransition(
                      opacity: _fadeAnimation,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.0),
                        child: EventCard(
                          event: e,
                          playerData: playerData,
                          onReturn: _reloadData,
                        ),
                      ),
                    );
                  },
                );
              }).toList(),
            ),
            if (showDots) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: filteredEvents.asMap().entries.map((entry) {
                  final isSelected = activeDot == entry.key;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: isSelected ? 22.0 : 7.0,
                    height: 7.0,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 3.5,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: isSelected
                          ? AppColors.verdeVale
                          : AppColors.cinzaBorda,
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: AppColors.verdeVale.withValues(
                                  alpha: 0.3,
                                ),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : [],
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        );
      },
    );
  }
}
