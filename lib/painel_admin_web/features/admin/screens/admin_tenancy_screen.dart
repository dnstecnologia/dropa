import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/admin_item_card.dart';
import 'package:oenigma/core/widgets/admin_modal.dart';
import 'package:oenigma/painel_admin_web/features/admin/repositories/admin_repository.dart';

/// Tela de Gerenciamento de Tenants (Criadores / Organizações Isoladas) do Backoffice.
class AdminTenancyScreen extends ConsumerStatefulWidget {
  const AdminTenancyScreen({super.key});

  @override
  ConsumerState<AdminTenancyScreen> createState() => _AdminTenancyScreenState();
}

class _AdminTenancyScreenState extends ConsumerState<AdminTenancyScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String _statusFilter = 'todos'; // 'todos', 'active', 'suspended'
  List<Map<String, dynamic>> _tenants = [];

  @override
  void initState() {
    super.initState();
    _loadTenants();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTenants() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(adminRepositoryProvider).listTenants();
      if (mounted) {
        setState(() {
          _tenants = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnack('Erro ao carregar tenants: $e', isError: true);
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

  List<Map<String, dynamic>> get _filteredTenants {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _tenants.where((t) {
      final status = (t['tenantStatus'] ?? 'active').toString().toLowerCase();
      if (_statusFilter == 'active' && status == 'suspended') return false;
      if (_statusFilter == 'suspended' && status != 'suspended') return false;

      if (q.isNotEmpty) {
        final name = (t['name'] ?? '').toString().toLowerCase();
        final email = (t['email'] ?? '').toString().toLowerCase();
        final tenantId = (t['tenantId'] ?? '').toString().toLowerCase();
        final tenantName = (t['tenantName'] ?? '').toString().toLowerCase();
        if (!name.contains(q) &&
            !email.contains(q) &&
            !tenantId.contains(q) &&
            !tenantName.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _openProvisionOrEditModal({Map<String, dynamic>? tenant}) async {
    final isEdit = tenant != null;
    final emailCtrl = TextEditingController(
      text: (tenant?['email'] ?? '').toString(),
    );
    final tenantNameCtrl = TextEditingController(
      text: (tenant?['tenantName'] ?? tenant?['name'] ?? '').toString(),
    );
    final tenantIdCtrl = TextEditingController(
      text: (tenant?['tenantId'] ?? '').toString(),
    );
    final commissionCtrl = TextEditingController(
      text: (tenant?['commissionRate'] ?? 10).toString(),
    );
    final maxEventsCtrl = TextEditingController(
      text: (tenant?['maxActiveEvents'] ?? 10).toString(),
    );
    final notesCtrl = TextEditingController(
      text: (tenant?['tenantNotes'] ?? '').toString(),
    );
    String tenantStatus =
        (tenant?['tenantStatus'] ?? 'active').toString().toLowerCase();
    String role = (tenant?['role'] ?? 'creator').toString().toLowerCase();
    if (!['creator', 'admin', 'player'].contains(role)) role = 'creator';
    bool pauseOnSuspend = true;
    bool isSaving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AdminModal(
            title: isEdit ? 'Configurar Tenant' : 'Provisionar Novo Criador',
            maxWidth: 540,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isEdit) ...[
                  TextField(
                    controller: emailCtrl,
                    style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                    decoration: _inputDeco(
                      'E-mail do Usuário Cadastrado *',
                      'criador@dominio.com',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: tenantNameCtrl,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDeco(
                          'Nome da Organização / Criador',
                          'Ex: Canal Aventuras',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: tenantIdCtrl,
                        style: GoogleFonts.orbitron(
                          color: AppColors.amareloVale,
                          fontSize: 12.5,
                        ),
                        decoration: _inputDeco(
                          'Código Tenant (Isolamento)',
                          'Ex: TENANT-ADV01',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: commissionCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: GoogleFonts.orbitron(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDeco('Taxa da Plataforma (%)', '10'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: maxEventsCtrl,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.orbitron(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDeco('Limite de Eventos', '10'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: tenantStatus == 'suspended'
                            ? 'suspended'
                            : 'active',
                        dropdownColor: const Color(0xFF131D24),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDeco('Status do Tenant', ''),
                        items: const [
                          DropdownMenuItem(
                            value: 'active',
                            child: Text('Ativo (Studio Liberado)'),
                          ),
                          DropdownMenuItem(
                            value: 'suspended',
                            child: Text('Suspenso (Bloqueado)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => tenantStatus = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: role,
                        dropdownColor: const Color(0xFF131D24),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: _inputDeco('Papel na Plataforma', ''),
                        items: const [
                          DropdownMenuItem(
                            value: 'creator',
                            child: Text('Creator (Studio Mobile)'),
                          ),
                          DropdownMenuItem(
                            value: 'admin',
                            child: Text('Admin Backoffice'),
                          ),
                          DropdownMenuItem(
                            value: 'player',
                            child: Text('Player (Revogar Studio)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => role = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (tenantStatus == 'suspended') ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Pausar eventos abertos deste tenant automaticamente',
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
                    ),
                    activeThumbColor: AppColors.danger,
                    value: pauseOnSuspend,
                    onChanged: (v) => setDialogState(() => pauseOnSuspend = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                  decoration: _inputDeco(
                    'Observações Internas (Governança)',
                    'Contrato, acordo comercial ou motivo de suspensão...',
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
                              if (!isEdit && emailCtrl.text.trim().isEmpty) {
                                _showSnack(
                                  'Informe o e-mail do usuário.',
                                  isError: true,
                                );
                                return;
                              }
                              setDialogState(() => isSaving = true);
                              try {
                                await ref
                                    .read(adminRepositoryProvider)
                                    .updateTenantConfig(
                                      userId: isEdit
                                          ? tenant['objectId'].toString()
                                          : null,
                                      email: isEdit ? null : emailCtrl.text.trim(),
                                      tenantId: tenantIdCtrl.text.trim(),
                                      tenantName: tenantNameCtrl.text.trim(),
                                      tenantStatus: tenantStatus,
                                      commissionRate: double.tryParse(
                                            commissionCtrl.text
                                                .replaceAll(',', '.')
                                                .trim(),
                                          ) ??
                                          10.0,
                                      maxActiveEvents: int.tryParse(
                                            maxEventsCtrl.text.trim(),
                                          ) ??
                                          10,
                                      tenantNotes: notesCtrl.text.trim(),
                                      role: role,
                                      pauseEventsOnSuspend: pauseOnSuspend,
                                    );
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                              } catch (e) {
                                setDialogState(() => isSaving = false);
                                _showSnack(
                                  'Erro ao salvar tenant: $e',
                                  isError: true,
                                );
                              }
                            },
                      icon: const FaIcon(FontAwesomeIcons.check, size: 13),
                      label: Text(isSaving ? 'Salvando...' : 'Salvar Tenant'),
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
      _showSnack('Configurações do tenant atualizadas!');
      await _loadTenants();
    }
  }

  InputDecoration _inputDeco(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: AppColors.cinzaMedio, fontSize: 12),
      hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
      filled: true,
      fillColor: const Color(0xFF0F171B),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1E3A45)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1E3A45)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTenants;
    final activeCount =
        _tenants.where((t) => t['tenantStatus'] != 'suspended').length;
    final suspendedCount = _tenants.length - activeCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTopHeader(
          total: _tenants.length,
          active: activeCount,
          suspended: suspendedCount,
        ),
        const SizedBox(height: 12),
        _buildFilterBar(),
        const SizedBox(height: 12),
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.verdeVale),
                )
              : filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhum tenant/criador encontrado.',
                        style: GoogleFonts.inter(color: AppColors.cinzaMedio),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) =>
                          _buildTenantCard(filtered[index]),
                    ),
        ),
      ],
    );
  }

  Widget _buildTopHeader({
    required int total,
    required int active,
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
            FontAwesomeIcons.buildingUser,
            color: AppColors.verdeVale,
            size: 16,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GERENCIAMENTO MULTI-TENANT',
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  'Controle de organizações, limites de eventos, comissões e isolamento dos criadores.',
                  style: GoogleFonts.inter(
                    color: AppColors.cinzaMedio,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          _pillStat('TENANTS', '$total', AppColors.verdeVale),
          const SizedBox(width: 8),
          _pillStat('ATIVOS', '$active', AppColors.amareloVale),
          const SizedBox(width: 8),
          _pillStat('SUSPENSOS', '$suspended', AppColors.danger),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: () => _openProvisionOrEditModal(),
            icon: const FaIcon(FontAwesomeIcons.userPlus, size: 12),
            label: const Text('Provisionar Criador'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.amareloVale,
              foregroundColor: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillStat(String label, String value, Color color) {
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

  Widget _buildFilterBar() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38,
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
              decoration: InputDecoration(
                hintText: 'Buscar por organização, nome, e-mail ou Tenant ID...',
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
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF131D24),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF1E3A45)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _statusFilter,
              dropdownColor: const Color(0xFF131D24),
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
              items: const [
                DropdownMenuItem(value: 'todos', child: Text('Todos')),
                DropdownMenuItem(value: 'active', child: Text('Ativos')),
                DropdownMenuItem(value: 'suspended', child: Text('Suspensos')),
              ],
              onChanged: (v) => setState(() => _statusFilter = v ?? 'todos'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: _loadTenants,
          icon: const FaIcon(
            FontAwesomeIcons.arrowsRotate,
            color: AppColors.verdeVale,
            size: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildTenantCard(Map<String, dynamic> t) {
    final isSuspended = t['tenantStatus'] == 'suspended';
    final role = (t['role'] ?? 'creator').toString().toUpperCase();
    final tenantName = (t['tenantName'] ?? t['name'] ?? 'Criador').toString();
    final tenantId = (t['tenantId'] ?? '').toString();
    final subtitle =
        'ID: $tenantId • ${t['email'] ?? ''} • Papel: $role • Eventos: ${t['totalEvents'] ?? 0}/${t['maxActiveEvents'] ?? 10} (${t['openEvents'] ?? 0} ativos) • Taxa: ${t['commissionRate'] ?? 10}%';

    return AdminItemCard(
      icon: t['isAdmin'] == true
          ? FontAwesomeIcons.shieldHalved
          : FontAwesomeIcons.buildingUser,
      title: tenantName,
      statusText: isSuspended ? 'Suspenso' : 'Ativo',
      statusColor: isSuspended ? AppColors.danger : AppColors.verdeVale,
      subtitle: subtitle,
      actions: [
        InkWell(
          onTap: () => _openProvisionOrEditModal(tenant: t),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.amareloVale.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.amareloVale.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FaIcon(
                  FontAwesomeIcons.sliders,
                  size: 11,
                  color: AppColors.amareloVale,
                ),
                const SizedBox(width: 6),
                Text(
                  'Gerenciar Tenant',
                  style: GoogleFonts.inter(
                    color: AppColors.amareloVale,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
