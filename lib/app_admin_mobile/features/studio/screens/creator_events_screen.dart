import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_ai_forge_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_event_cockpit_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/creator_event_editor_sheet.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Aba principal do Studio Creator Mobile: listagem, filtro e criação rápida de eventos.
class CreatorEventsScreen extends ConsumerStatefulWidget {
  const CreatorEventsScreen({super.key});

  @override
  ConsumerState<CreatorEventsScreen> createState() =>
      _CreatorEventsScreenState();
}

class _CreatorEventsScreenState extends ConsumerState<CreatorEventsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _statusFilter = 'todos'; // 'todos', 'open', 'draft'
  bool _isLoading = true;
  List<ParseObject> _events = [];

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(creatorRepositoryProvider).fetchEvents();
      if (mounted) {
        setState(() {
          _events = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        showStudioSnackBar(context, 'Erro ao buscar eventos: $e', isError: true);
      }
    }
  }

  Future<void> _openCreateEvent() async {
    final created = await CreatorEventEditorSheet.show(context);
    if (created) {
      await _loadEvents();
    }
  }

  Future<void> _openAiForge() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreatorAiForgeScreen()),
    );
    if (mounted) {
      await _loadEvents();
    }
  }

  Future<void> _openCockpit(ParseObject event) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreatorEventCockpitScreen(event: event),
      ),
    );
    if (changed == true) {
      await _loadEvents();
    }
  }

  List<ParseObject> get _filteredEvents {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _events.where((ev) {
      final status = (ev.get<String>('status') ?? 'draft').toLowerCase();
      if (_statusFilter == 'open' && status != 'open') return false;
      if (_statusFilter == 'draft' && status == 'open') return false;

      if (query.isNotEmpty) {
        final name =
            (ev.get<String>('title') ?? ev.get<String>('name') ?? '')
                .toLowerCase();
        final loc = (ev.get<String>('location') ?? '').toLowerCase();
        if (!name.contains(query) && !loc.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEvents;
    final openCount =
        _events.where((e) => e.get<String>('status') == 'open').length;
    final draftCount = _events.length - openCount;

    return StudioScaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateEvent,
        backgroundColor: AppColors.amareloVale,
        foregroundColor: Colors.black,
        icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
        label: Text(
          'NOVO EVENTO',
          style: GoogleFonts.cinzel(
            fontWeight: FontWeight.w900,
            fontSize: 11.5,
            letterSpacing: 0.7,
          ),
        ),
      ),
      body: Column(
        children: [
          StudioGlassHeader(
            title: 'STUDIO CREATOR',
            badgeLabel: 'FORJA DE EXPEDIÇÕES',
            badgeIcon: FontAwesomeIcons.compassDrafting,
            badgeColor: AppColors.amareloVale,
            showBackButton: false,
            trailing: StudioCircleIconButton(
              icon: FontAwesomeIcons.arrowsRotate,
              iconColor: AppColors.verdeVale,
              onTap: _loadEvents,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.amareloVale,
              backgroundColor: EnigmaStudioTokens.surface,
              onRefresh: _loadEvents,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                children: [
                  _buildKpiStrip(
                    total: _events.length,
                    open: openCount,
                    drafts: draftCount,
                  ),
                  const SizedBox(height: 12),
                  _buildAiForgeBanner(),
                  const SizedBox(height: 14),
                  _buildSearchAndFilters(),
                  const SizedBox(height: 16),
                  StudioSectionTitle(
                    title: 'Minhas Expedições',
                    icon: FontAwesomeIcons.mapLocationDot,
                    trailingLabel: '${filtered.length}',
                  ),
                  const SizedBox(height: 10),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.amareloVale,
                        ),
                      ),
                    )
                  else if (filtered.isEmpty)
                    _buildEmptyState()
                  else
                    ...filtered.map(_buildEventCard),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiStrip({
    required int total,
    required int open,
    required int drafts,
  }) {
    return Row(
      children: [
        Expanded(
          child: _KpiTile(
            label: 'EXPEDIÇÕES',
            value: '$total',
            color: AppColors.verdeVale,
            icon: FontAwesomeIcons.compass,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _KpiTile(
            label: 'ATIVAS',
            value: '$open',
            color: AppColors.amareloVale,
            icon: FontAwesomeIcons.towerBroadcast,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _KpiTile(
            label: 'RASCUNHOS',
            value: '$drafts',
            color: EnigmaStudioTokens.mutedText,
            icon: FontAwesomeIcons.filePen,
          ),
        ),
      ],
    );
  }

  Widget _buildAiForgeBanner() {
    return GestureDetector(
      onTap: _openAiForge,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1A2A33),
              EnigmaStudioTokens.surface,
              AppColors.verdeVale.withValues(alpha: 0.16),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.amareloVale.withValues(alpha: 0.55),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const StudioIconBadge(
              icon: FontAwesomeIcons.wandMagicSparkles,
              color: AppColors.amareloVale,
              size: 40,
              iconSize: 16,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ETAPA DE CRIAÇÃO COM IA',
                    style: GoogleFonts.cinzel(
                      color: AppColors.amareloVale,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Crie evento, fases, enigmas e dicas em segundos e revise antes de salvar.',
                    style: GoogleFonts.inter(
                      color: Colors.white70,
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.amareloVale,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'FORJAR',
                style: GoogleFonts.cinzel(
                  color: Colors.black,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            filled: true,
            fillColor: EnigmaStudioTokens.surface,
            hintText: 'Buscar por nome ou cidade...',
            hintStyle: GoogleFonts.inter(
              color: EnigmaStudioTokens.mutedText,
              fontSize: 12.5,
            ),
            prefixIcon: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: FaIcon(
                FontAwesomeIcons.magnifyingGlass,
                size: 14,
                color: AppColors.verdeVale,
              ),
            ),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 42, minHeight: 20),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: EnigmaStudioTokens.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.verdeVale,
                width: 1.4,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _filterPill('todos', 'TODOS'),
            const SizedBox(width: 8),
            _filterPill('open', 'PUBLICADOS'),
            const SizedBox(width: 8),
            _filterPill('draft', 'RASCUNHOS'),
          ],
        ),
      ],
    );
  }

  Widget _filterPill(String value, String label) {
    final selected = _statusFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.amareloVale.withValues(alpha: 0.16)
              : EnigmaStudioTokens.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.amareloVale : EnigmaStudioTokens.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.cinzel(
            color: selected ? AppColors.amareloVale : EnigmaStudioTokens.mutedText,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return StudioCard(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      child: Column(
        children: [
          const StudioIconBadge(
            icon: FontAwesomeIcons.compass,
            color: AppColors.verdeVale,
            size: 56,
            iconSize: 24,
          ),
          const SizedBox(height: 14),
          Text(
            'ESTÚDIO PRONTO PARA CRIAR',
            textAlign: TextAlign.center,
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Você ainda não possui eventos neste filtro. Crie sua primeira caça ao tesouro pelo celular!',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: EnigmaStudioTokens.mutedText,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(ParseObject event) {
    final title =
        event.get<String>('title') ?? event.get<String>('name') ?? 'Evento';
    final location = event.get<String>('location') ?? 'Local não definido';
    final eventType = event.get<String>('eventType') ?? 'classic';
    final isClassic = eventType == 'classic';
    final status = event.get<String>('status') ?? 'draft';
    final isOpen = status == 'open';
    final modStatus = (event.get<String>('moderationStatus') ?? 'approved').toLowerCase();
    final prize = event.get<dynamic>('prize')?.toString() ?? 'R\$ 0,00';
    final players = event.get<num>('playerCount')?.toInt() ?? 0;

    return StudioCard(
      margin: const EdgeInsets.only(bottom: 12),
      borderColor: (modStatus == 'rejected' || modStatus == 'suspended')
          ? AppColors.danger.withValues(alpha: 0.55)
          : (isOpen
              ? AppColors.verdeVale.withValues(alpha: 0.45)
              : EnigmaStudioTokens.border),
      onTap: () => _openCockpit(event),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StudioPill(
                      label: isClassic ? 'CLÁSSICO' : 'ACHE & GANHE',
                      icon: isClassic
                          ? FontAwesomeIcons.compass
                          : FontAwesomeIcons.gem,
                      color: isClassic ? AppColors.verdeVale : AppColors.amareloVale,
                    ),
                    StudioPill(
                      label: isOpen ? 'PUBLICADO' : 'RASCUNHO',
                      icon: isOpen
                          ? FontAwesomeIcons.circleCheck
                          : FontAwesomeIcons.filePen,
                      color: isOpen ? AppColors.verdeVale : EnigmaStudioTokens.mutedText,
                    ),
                    if (modStatus != 'approved')
                      StudioPill(
                        label: modStatus == 'pending_review'
                            ? 'EM REVISÃO'
                            : (modStatus == 'suspended' ? 'SUSPENSO' : 'RECUSADO'),
                        icon: FontAwesomeIcons.shieldHalved,
                        color: modStatus == 'pending_review'
                            ? AppColors.amareloVale
                            : AppColors.danger,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const FaIcon(
                FontAwesomeIcons.chevronRight,
                size: 12,
                color: AppColors.amareloVale,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.locationDot,
                size: 11,
                color: EnigmaStudioTokens.mutedText,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: EnigmaStudioTokens.mutedText,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: EnigmaStudioTokens.border, height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.trophy,
                      size: 12,
                      color: AppColors.amareloVale,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        prize,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          color: AppColors.amareloVale,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.users,
                      size: 12,
                      color: AppColors.verdeVale,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$players caçadores',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.orbitron(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final FaIconData icon;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return StudioCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              FaIcon(icon, size: 12, color: color),
              Text(
                value,
                style: GoogleFonts.orbitron(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cinzel(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
