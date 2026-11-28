import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/admin_item_card.dart';
import 'package:oenigma/core/widgets/admin_modal.dart';
import 'package:oenigma/painel_admin_web/features/admin/repositories/admin_repository.dart';

/// Tela de Governança & Moderação de Eventos e Desafios Publicados (Backoffice).
/// Sem ferramentas de criação de conteúdo — foco exclusivo em auditoria, aprovação e suspensão.
class AdminModerationScreen extends ConsumerStatefulWidget {
  const AdminModerationScreen({super.key});

  @override
  ConsumerState<AdminModerationScreen> createState() =>
      _AdminModerationScreenState();
}

class _AdminModerationScreenState extends ConsumerState<AdminModerationScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String _statusFilter = 'todos'; // 'todos', 'open', 'draft', 'suspended'
  String _tenantFilter = 'todos';
  List<Map<String, dynamic>> _events = [];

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
      final list =
          await ref.read(adminRepositoryProvider).listEventsForModeration();
      if (mounted) {
        setState(() {
          _events = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnack('Erro ao carregar fila de moderação: $e', isError: true);
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.inter(color: Colors.white)),
        backgroundColor: isError ? AppColors.danger : AppColors.verdeVale,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<String> get _tenantOptions {
    final set = <String>{};
    for (final ev in _events) {
      final t = (ev['creatorName'] ?? ev['tenantId'] ?? '').toString().trim();
      if (t.isNotEmpty) set.add(t);
    }
    return ['todos', ...set.toList()..sort()];
  }

  List<Map<String, dynamic>> get _filteredEvents {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _events.where((ev) {
      final status = (ev['status'] ?? 'draft').toString().toLowerCase();
      final modStatus =
          (ev['moderationStatus'] ?? 'approved').toString().toLowerCase();
      final tenantLabel =
          (ev['creatorName'] ?? ev['tenantId'] ?? '').toString().trim();

      if (_statusFilter == 'open' && status != 'open') return false;
      if (_statusFilter == 'draft' &&
          (status == 'open' ||
              modStatus == 'suspended' ||
              modStatus == 'rejected')) {
        return false;
      }
      if (_statusFilter == 'suspended' &&
          modStatus != 'suspended' &&
          modStatus != 'rejected') {
        return false;
      }

      if (_tenantFilter != 'todos' && tenantLabel != _tenantFilter) {
        return false;
      }

      if (q.isNotEmpty) {
        final title = (ev['title'] ?? '').toString().toLowerCase();
        final loc = (ev['location'] ?? '').toString().toLowerCase();
        final creator = (ev['creatorName'] ?? '').toString().toLowerCase();
        final tenantId = (ev['tenantId'] ?? '').toString().toLowerCase();
        if (!title.contains(q) &&
            !loc.contains(q) &&
            !creator.contains(q) &&
            !tenantId.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _openAuditModal(Map<String, dynamic> event) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: AppColors.amareloVale),
      ),
    );

    Map<String, dynamic> details = {};
    try {
      details = await ref
          .read(adminRepositoryProvider)
          .inspectEventForModeration(event['objectId'].toString());
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showSnack('Erro ao inspecionar conteúdo: $e', isError: true);
        return;
      }
    }

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    final phases = (details['phases'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final enigmas = (details['enigmas'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => AdminModal(
        title: 'Auditoria: ${event['title'] ?? 'Evento'}',
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _metaChip(
                  'TENANT: ${event['tenantId'] ?? 'GLOBAL'}',
                  AppColors.verdeVale,
                ),
                _metaChip(
                  'CRIADOR: ${event['creatorName'] ?? 'Plataforma'}',
                  AppColors.amareloVale,
                ),
                _metaChip(
                  'MODALIDADE: ${(event['eventType'] ?? 'classic').toString().toUpperCase()}',
                  AppColors.info,
                ),
                _metaChip(
                  'LOCAL: ${event['location'] ?? 'N/A'}',
                  AppColors.cinzaMedio,
                ),
              ],
            ),
            if ((event['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF131D24),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF1E3A45)),
                ),
                child: Text(
                  event['description'].toString(),
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'FASES (${phases.length}) & ENIGMAS (${enigmas.length}) — SOMENTE LEITURA',
              style: GoogleFonts.cinzel(
                color: AppColors.amareloVale,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),
            if (enigmas.isEmpty)
              Text(
                'Nenhum enigma cadastrado neste evento ainda.',
                style: GoogleFonts.inter(
                  color: AppColors.cinzaMedio,
                  fontSize: 12.5,
                ),
              )
            else
              ...enigmas.map((en) {
                final type = (en['type'] ?? 'text').toString().toUpperCase();
                final coords = (en['compassCoords'] ?? '').toString();
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131D24),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF1E3A45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '#${en['order'] ?? 1}',
                            style: GoogleFonts.orbitron(
                              color: AppColors.amareloVale,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _metaChip(type, AppColors.verdeVale),
                          const SizedBox(width: 6),
                          _metaChip(
                            (en['difficulty'] ?? 'MÉDIA').toString(),
                            AppColors.cinzaMedio,
                          ),
                          const Spacer(),
                          if (coords.isNotEmpty)
                            Text(
                              coords,
                              style: GoogleFonts.orbitron(
                                color: Colors.white54,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if ((en['title'] ?? '').toString().isNotEmpty)
                        Text(
                          en['title'].toString(),
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        (en['instruction'] ?? '').toString(),
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _openModerationDecisionModal(Map<String, dynamic> event) async {
    final notesCtrl = TextEditingController(
      text: (event['moderationNotes'] ?? '').toString(),
    );
    String modStatus =
        (event['moderationStatus'] ?? 'approved').toString().toLowerCase();
    bool publishIfApproved =
        (event['status'] ?? 'draft').toString().toLowerCase() == 'open';
    bool isSaving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AdminModal(
            title: 'Decisão de Moderação',
            maxWidth: 520,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Evento: ${event['title'] ?? ''}',
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Criador: ${event['creatorName'] ?? 'Plataforma'} (${event['tenantId'] ?? ''})',
                  style: GoogleFonts.inter(
                    color: AppColors.cinzaMedio,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: [
                    'approved',
                    'pending_review',
                    'suspended',
                    'rejected',
                  ].contains(modStatus)
                      ? modStatus
                      : 'approved',
                  dropdownColor: const Color(0xFF131D24),
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Status de Moderação',
                    labelStyle: const TextStyle(color: AppColors.cinzaMedio),
                    filled: true,
                    fillColor: const Color(0xFF0F171B),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF1E3A45)),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'approved',
                      child: Text('Aprovado (Liberado na plataforma)'),
                    ),
                    DropdownMenuItem(
                      value: 'pending_review',
                      child: Text('Em Revisão'),
                    ),
                    DropdownMenuItem(
                      value: 'suspended',
                      child: Text('Suspenso (Pausa automaticamente)'),
                    ),
                    DropdownMenuItem(
                      value: 'rejected',
                      child: Text('Rejeitado (Bloqueado para publicação)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => modStatus = v);
                  },
                ),
                if (modStatus == 'approved') ...[
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Manter evento visível/publicado (status: open)',
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                    ),
                    activeThumbColor: AppColors.verdeVale,
                    value: publishIfApproved,
                    onChanged: (v) =>
                        setDialogState(() => publishIfApproved = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Motivo / Parecer de Auditoria',
                    hintText: 'Ex: Coordenadas verificadas, sem risco físico.',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xFF0F171B),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF1E3A45)),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: isSaving
                          ? null
                          : () async {
                              setDialogState(() => isSaving = true);
                              try {
                                await ref
                                    .read(adminRepositoryProvider)
                                    .moderateEvent(
                                      eventId: event['objectId'].toString(),
                                      moderationStatus: modStatus,
                                      moderationNotes: notesCtrl.text.trim(),
                                      newStatus: modStatus == 'approved'
                                          ? (publishIfApproved
                                              ? 'open'
                                              : 'draft')
                                          : null,
                                    );
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                              } catch (e) {
                                setDialogState(() => isSaving = false);
                                _showSnack(
                                  'Erro ao aplicar moderação: $e',
                                  isError: true,
                                );
                              }
                            },
                      icon: const FaIcon(FontAwesomeIcons.check, size: 13),
                      label: Text(isSaving ? 'Salvando...' : 'Aplicar Decisão'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    if (saved == true) {
      _showSnack('Decisão de moderação aplicada!');
      await _loadEvents();
    }
  }

  Future<void> _confirmDeleteEvent(Map<String, dynamic> event) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF131D24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.danger),
        ),
        title: Text(
          'Remover Evento da Plataforma?',
          style: GoogleFonts.cinzel(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        content: Text(
          'Isso removerá permanentemente "${event['title']}" e todos os seus enigmas. Use apenas em casos graves de violação.',
          style: GoogleFonts.inter(color: AppColors.cinzaMedio, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref
          .read(adminRepositoryProvider)
          .deleteEventAdmin(event['objectId'].toString());
      _showSnack('Evento removido pelo Backoffice.');
      await _loadEvents();
    } catch (e) {
      _showSnack('Erro ao remover: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEvents;
    final openCount =
        _events.where((e) => e['status'] == 'open').length;
    final suspendedCount = _events
        .where(
          (e) =>
              e['moderationStatus'] == 'suspended' ||
              e['moderationStatus'] == 'rejected',
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTopGovernanceBar(
          total: _events.length,
          open: openCount,
          suspended: suspendedCount,
        ),
        const SizedBox(height: 12),
        _buildFiltersRow(),
        const SizedBox(height: 12),
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.verdeVale),
                )
              : filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhum evento encontrado para este filtro de auditoria.',
                        style: GoogleFonts.inter(color: AppColors.cinzaMedio),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) =>
                          _buildModerationCard(filtered[index]),
                    ),
        ),
      ],
    );
  }

  Widget _buildTopGovernanceBar({
    required int total,
    required int open,
    required int suspended,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1E3A45)),
      ),
      child: Row(
        children: [
          const FaIcon(
            FontAwesomeIcons.scaleBalanced,
            color: AppColors.amareloVale,
            size: 16,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GOVERNANÇA & MODERAÇÃO DE EVENTOS',
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  'Auditoria de eventos publicados pelos criadores no Studio Creator Mobile (somente moderação).',
                  style: GoogleFonts.inter(
                    color: AppColors.cinzaMedio,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          _statBadge('TOTAL', '$total', AppColors.verdeVale),
          const SizedBox(width: 8),
          _statBadge('ATIVOS', '$open', AppColors.amareloVale),
          const SizedBox(width: 8),
          _statBadge('SUSPENSOS', '$suspended', AppColors.danger),
          const SizedBox(width: 10),
          IconButton(
            onPressed: _loadEvents,
            tooltip: 'Atualizar fila',
            icon: const FaIcon(
              FontAwesomeIcons.arrowsRotate,
              color: AppColors.verdeVale,
              size: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBadge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: GoogleFonts.cinzel(
              color: color,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.orbitron(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltersRow() {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 38,
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
              decoration: InputDecoration(
                hintText: 'Filtrar por evento, cidade, criador ou tenantId...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.verdeVale,
                  size: 18,
                ),
                filled: true,
                fillColor: const Color(0xFF131D24),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF1E3A45)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF1E3A45)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _dropdownFilter(
          value: _statusFilter,
          items: const [
            DropdownMenuItem(value: 'todos', child: Text('Todos os Status')),
            DropdownMenuItem(value: 'open', child: Text('Publicados (Open)')),
            DropdownMenuItem(value: 'draft', child: Text('Rascunhos')),
            DropdownMenuItem(
              value: 'suspended',
              child: Text('Suspensos / Rejeitados'),
            ),
          ],
          onChanged: (v) => setState(() => _statusFilter = v ?? 'todos'),
        ),
        const SizedBox(width: 10),
        _dropdownFilter(
          value: _tenantOptions.contains(_tenantFilter) ? _tenantFilter : 'todos',
          items: _tenantOptions
              .map(
                (t) => DropdownMenuItem(
                  value: t,
                  child: Text(t == 'todos' ? 'Todos os Tenants' : t),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => _tenantFilter = v ?? 'todos'),
        ),
      ],
    );
  }

  Widget _dropdownFilter({
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1E3A45)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          dropdownColor: const Color(0xFF131D24),
          style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildModerationCard(Map<String, dynamic> event) {
    final status = (event['status'] ?? 'draft').toString().toLowerCase();
    final modStatus =
        (event['moderationStatus'] ?? 'approved').toString().toLowerCase();
    final isSuspended = modStatus == 'suspended' || modStatus == 'rejected';

    Color statusColor;
    String statusText;
    if (isSuspended) {
      statusColor = AppColors.danger;
      statusText = modStatus == 'rejected' ? 'Rejeitado' : 'Suspenso';
    } else if (status == 'open') {
      statusColor = AppColors.verdeVale;
      statusText = 'Publicado';
    } else {
      statusColor = AppColors.amareloVale;
      statusText = 'Rascunho';
    }

    final creatorLabel =
        '${event['creatorName'] ?? 'Plataforma'} (${event['tenantId'] ?? 'GLOBAL'})';
    final subtitle =
        '$creatorLabel • ${event['eventType'] == 'find_and_win' ? 'Ache & Ganhe' : 'Clássico'} • ${event['enigmasCount'] ?? 0} enigmas • ${event['playerCount'] ?? 0} jogadores • Prêmio: ${event['prize'] ?? 'R\$ 0,00'}';

    return AdminItemCard(
      icon: event['eventType'] == 'find_and_win'
          ? FontAwesomeIcons.gem
          : FontAwesomeIcons.compass,
      title: (event['title'] ?? 'Evento').toString(),
      statusText: statusText,
      statusColor: statusColor,
      subtitle: subtitle,
      actions: [
        _actionBtn(
          'Inspecionar',
          FontAwesomeIcons.eye,
          AppColors.verdeVale,
          () => _openAuditModal(event),
        ),
        const SizedBox(width: 6),
        _actionBtn(
          'Moderar',
          FontAwesomeIcons.scaleBalanced,
          AppColors.amareloVale,
          () => _openModerationDecisionModal(event),
        ),
        const SizedBox(width: 6),
        _actionBtn(
          'Remover',
          FontAwesomeIcons.trashCan,
          AppColors.danger,
          () => _confirmDeleteEvent(event),
        ),
      ],
    );
  }

  Widget _actionBtn(
    String label,
    FaIconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, size: 11, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.inter(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: GoogleFonts.orbitron(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
