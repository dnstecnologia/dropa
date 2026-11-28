import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_enigma_editor_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_playtest_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/services/creator_qr_pdf_exporter.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/creator_enigma_preview_sheet.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/creator_event_editor_sheet.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Cockpit mobile-first de uma Expedição: permite editar evento, publicar/pausar,
/// gerenciar fases (no modo Clássico) e criar/editar/testar enigmas.
class CreatorEventCockpitScreen extends ConsumerStatefulWidget {
  final ParseObject event;

  const CreatorEventCockpitScreen({super.key, required this.event});

  @override
  ConsumerState<CreatorEventCockpitScreen> createState() =>
      _CreatorEventCockpitScreenState();
}

class _CreatorEventCockpitScreenState
    extends ConsumerState<CreatorEventCockpitScreen> {
  late ParseObject _event;
  bool _isLoading = true;
  bool _hasChanges = false;
  List<ParseObject> _phases = [];
  List<ParseObject> _enigmas = [];
  Map<String, dynamic>? _analytics;
  String? _selectedPhaseId;

  bool get _isClassic =>
      (_event.get<String>('eventType') ?? 'classic') == 'classic';

  @override
  void initState() {
    super.initState();
    _event = widget.event;
    _loadCockpitData();
  }

  Future<void> _loadCockpitData() async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(creatorRepositoryProvider);
      final events = await repo.fetchEvents();
      final freshIdx = events.indexWhere((e) => e.objectId == _event.objectId);
      if (freshIdx != -1) {
        _event = events[freshIdx];
      }

      if (_isClassic) {
        _phases = await repo.fetchPhases(_event.objectId!);
        if (_phases.isNotEmpty) {
          final stillExists = _phases.any((p) => p.objectId == _selectedPhaseId);
          if (!stillExists) {
            _selectedPhaseId = _phases.first.objectId;
          }
          _enigmas = await repo.fetchEnigmas(
            eventId: _event.objectId!,
            phaseId: _selectedPhaseId,
          );
        } else {
          _selectedPhaseId = null;
          _enigmas = [];
        }
      } else {
        _phases = [];
        _selectedPhaseId = null;
        _enigmas = await repo.fetchEnigmas(eventId: _event.objectId!);
      }

      try {
        _analytics = await repo.fetchEventAnalytics(_event.objectId!);
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao carregar dados: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectPhase(String phaseId) async {
    setState(() {
      _selectedPhaseId = phaseId;
      _isLoading = true;
    });
    try {
      _enigmas = await ref.read(creatorRepositoryProvider).fetchEnigmas(
            eventId: _event.objectId!,
            phaseId: phaseId,
          );
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao buscar enigmas: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _togglePublish() async {
    final currentStatus = _event.get<String>('status') ?? 'draft';
    final nextStatus = currentStatus == 'open' ? 'draft' : 'open';

    try {
      await ref
          .read(creatorRepositoryProvider)
          .toggleEventStatus(_event.objectId!, nextStatus);
      _hasChanges = true;
      await _loadCockpitData();
      if (mounted) {
        showStudioSnackBar(
          context,
          nextStatus == 'open'
              ? 'Evento publicado para os caçadores!'
              : 'Evento movido para rascunho.',
        );
      }
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao alterar status: $e', isError: true);
      }
    }
  }

  Future<void> _deleteEvent() async {
    final title = _event.get<String>('title') ?? _event.get<String>('name') ?? 'este evento';
    final confirmed = await showStudioConfirmDialog(
      context,
      title: 'Excluir Expedição?',
      message:
          'Deseja excluir "$title" e todas as suas fases e enigmas? Esta ação não pode ser desfeita.',
      confirmLabel: 'EXCLUIR EVENTO',
    );
    if (!confirmed) return;

    try {
      await ref.read(creatorRepositoryProvider).deleteEvent(_event.objectId!);
      if (!mounted) return;
      showStudioSnackBar(context, 'Evento excluído.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao excluir: $e', isError: true);
      }
    }
  }

  Future<void> _duplicateEvent() async {
    final confirmed = await showStudioConfirmDialog(
      context,
      title: 'Duplicar Expedição?',
      message:
          'Será criado um rascunho completo clonando evento, fases, enigmas e dicas.',
      confirmLabel: 'DUPLICAR',
      accentColor: AppColors.amareloVale,
      icon: FontAwesomeIcons.copy,
    );
    if (!confirmed) return;

    try {
      final newId = await ref
          .read(creatorRepositoryProvider)
          .duplicateEvent(_event.objectId!);
      _hasChanges = true;
      if (!mounted) return;
      showStudioSnackBar(
        context,
        'Expedição duplicada como rascunho (ID: $newId)!',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao duplicar: $e', isError: true);
      }
    }
  }

  Future<void> _resubmitForReview() async {
    try {
      await ref
          .read(creatorRepositoryProvider)
          .resubmitEventForReview(_event.objectId!);
      _hasChanges = true;
      await _loadCockpitData();
      if (mounted) {
        showStudioSnackBar(
          context,
          'Expedição reenviada para revisão da moderação!',
        );
      }
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao reenviar: $e', isError: true);
      }
    }
  }

  Future<void> _openPlaytest() async {
    final allEnigmas = await ref
        .read(creatorRepositoryProvider)
        .fetchEnigmas(eventId: _event.objectId!);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatorPlaytestScreen(
          event: _event,
          enigmas: allEnigmas,
        ),
      ),
    );
  }

  Future<void> _exportQrPdf() async {
    final allEnigmas = await ref
        .read(creatorRepositoryProvider)
        .fetchEnigmas(eventId: _event.objectId!);
    if (!mounted) return;
    await CreatorQrPdfExporter.exportEventQrPdf(
      context,
      event: _event,
      enigmas: allEnigmas,
    );
  }

  Future<void> _copyInviteLink() async {
    final eventId = _event.objectId ?? '';
    final link = kIsWeb && Uri.base.scheme.startsWith('http')
        ? '${Uri.base.origin}${Uri.base.path}?eventId=$eventId'
        : 'https://oenigma.app/?eventId=$eventId';
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) {
      showStudioSnackBar(context, 'Link de convite copiado: $link');
    }
  }

  Future<void> _showPhaseEditor({ParseObject? phase}) async {
    final isEdit = phase != null;
    final nextOrder = _phases.length + 1;
    final titleCtrl = TextEditingController(
      text: phase?.get<String>('title') ?? 'Fase $nextOrder',
    );
    final orderCtrl = TextEditingController(
      text: (phase?.get<num>('order')?.toInt() ?? nextOrder).toString(),
    );
    bool isBlocked = phase?.get<bool>('isBlocked') == true;
    bool isSaving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
            decoration: const BoxDecoration(
              color: EnigmaStudioTokens.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(
                top: BorderSide(color: EnigmaStudioTokens.border, width: 1.4),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEdit ? 'EDITAR FASE' : 'NOVA FASE',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    SizedBox(
                      width: 90,
                      child: StudioTextField(
                        controller: orderCtrl,
                        label: 'Ordem',
                        useOrbitron: true,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StudioTextField(
                        controller: titleCtrl,
                        label: 'Nome da Fase',
                        hint: 'Ex: Câmara Inicial',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Fase Bloqueada',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  subtitle: Text(
                    'Mantém a fase trancada manualmente.',
                    style: GoogleFonts.inter(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 11.5,
                    ),
                  ),
                  activeThumbColor: AppColors.amareloVale,
                  value: isBlocked,
                  onChanged: (v) => setSheetState(() => isBlocked = v),
                ),
                const SizedBox(height: 14),
                StudioPrimaryButton(
                  label: isEdit ? 'SALVAR FASE' : 'CRIAR FASE',
                  icon: FontAwesomeIcons.check,
                  backgroundColor: AppColors.amareloVale,
                  foregroundColor: Colors.black,
                  isLoading: isSaving,
                  onPressed: () async {
                    setSheetState(() => isSaving = true);
                    try {
                      final newPhaseId = await ref
                          .read(creatorRepositoryProvider)
                          .savePhase(
                            eventId: _event.objectId!,
                            phaseId: phase?.objectId,
                            data: {
                              'title': titleCtrl.text.trim().isEmpty
                                  ? 'Fase ${orderCtrl.text}'
                                  : titleCtrl.text.trim(),
                              'order': int.tryParse(orderCtrl.text.trim()) ?? 1,
                              'isBlocked': isBlocked,
                              'status': isBlocked ? 'closed' : 'open',
                            },
                          );
                      if (!isEdit && newPhaseId.isNotEmpty) {
                        _selectedPhaseId = newPhaseId;
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop(true);
                    } catch (e) {
                      setSheetState(() => isSaving = false);
                      if (ctx.mounted) {
                        showStudioSnackBar(ctx, 'Erro: $e', isError: true);
                      }
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    );

    if (saved == true) {
      _hasChanges = true;
      await _loadCockpitData();
    }
  }

  Future<void> _deletePhase(ParseObject phase) async {
    final order = phase.get<num>('order')?.toInt() ?? 1;
    final confirmed = await showStudioConfirmDialog(
      context,
      title: 'Excluir Fase $order?',
      message: 'Todos os enigmas dentro desta fase também serão removidos.',
      confirmLabel: 'EXCLUIR FASE',
    );
    if (!confirmed) return;

    try {
      await ref.read(creatorRepositoryProvider).deletePhase(
            eventId: _event.objectId!,
            phaseId: phase.objectId!,
          );
      _hasChanges = true;
      await _loadCockpitData();
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao excluir fase: $e', isError: true);
      }
    }
  }

  Future<void> _openEnigmaEditor({
    ParseObject? enigma,
    Map<String, dynamic>? initialAiDraft,
  }) async {
    if (_isClassic && _selectedPhaseId == null) {
      showStudioSnackBar(
        context,
        'Crie uma fase antes de adicionar enigmas.',
        isError: true,
      );
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreatorEnigmaEditorScreen(
          eventId: _event.objectId!,
          eventType: _event.get<String>('eventType') ?? 'classic',
          phaseId: _isClassic ? _selectedPhaseId : null,
          enigma: enigma,
          suggestedOrder: _enigmas.length + 1,
          initialAiDraft: initialAiDraft,
        ),
      ),
    );

    if (saved == true) {
      _hasChanges = true;
      await _loadCockpitData();
    }
  }

  Future<void> _openEnigmaCopilot() async {
    if (_isClassic && _selectedPhaseId == null) {
      showStudioSnackBar(
        context,
        'Crie uma fase antes de gerar enigmas com IA.',
        isError: true,
      );
      return;
    }

    final promptCtrl = TextEditingController();
    String preferredType = 'text';
    String difficulty = 'MÉDIA';
    bool isGenerating = false;

    String? phaseTitle;
    if (_isClassic && _selectedPhaseId != null) {
      for (final p in _phases) {
        if (p.objectId == _selectedPhaseId) {
          phaseTitle = p.get<String>('title');
          break;
        }
      }
    }

    final suggestion = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
            decoration: const BoxDecoration(
              color: EnigmaStudioTokens.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(
                top: BorderSide(color: EnigmaStudioTokens.border, width: 1.4),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const StudioIconBadge(
                        icon: FontAwesomeIcons.wandMagicSparkles,
                        color: AppColors.amareloVale,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'COPILOTO IA • NOVO ENIGMA',
                          style: GoogleFonts.cinzel(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  StudioTextField(
                    controller: promptCtrl,
                    label: 'Descreva o Enigma Desejado *',
                    hint:
                        'Ex: Charada sobre a árvore centenária da praça levando ao QR Code da fonte',
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final opt in const [
                        ('text', 'CHARADA'),
                        ('qrcode', 'QR CODE'),
                        ('gps', 'GPS'),
                      ])
                        ChoiceChip(
                          label: Text(
                            opt.$2,
                            style: GoogleFonts.cinzel(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: preferredType == opt.$1
                                  ? Colors.black
                                  : Colors.white70,
                            ),
                          ),
                          selected: preferredType == opt.$1,
                          selectedColor: AppColors.amareloVale,
                          backgroundColor: EnigmaStudioTokens.surfaceDeep,
                          onSelected: (_) =>
                              setModalState(() => preferredType = opt.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: ['FÁCIL', 'MÉDIA', 'DIFÍCIL'].map((d) {
                      final sel = difficulty == d;
                      return ChoiceChip(
                        label: Text(
                          d,
                          style: GoogleFonts.cinzel(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: sel ? Colors.black : Colors.white70,
                          ),
                        ),
                        selected: sel,
                        selectedColor: AppColors.verdeVale,
                        backgroundColor: EnigmaStudioTokens.surfaceDeep,
                        onSelected: (_) => setModalState(() => difficulty = d),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  StudioPrimaryButton(
                    label: isGenerating
                        ? 'GERANDO RASCUNHO...'
                        : 'GERAR E ABRIR NO EDITOR',
                    icon: FontAwesomeIcons.wandMagicSparkles,
                    backgroundColor: AppColors.amareloVale,
                    foregroundColor: Colors.black,
                    isLoading: isGenerating,
                    onPressed: () async {
                      if (promptCtrl.text.trim().length < 3) {
                        showStudioSnackBar(
                          ctx,
                          'Descreva brevemente o enigma desejado.',
                          isError: true,
                        );
                        return;
                      }
                      setModalState(() => isGenerating = true);
                      try {
                        final res = await ref
                            .read(creatorRepositoryProvider)
                            .generateEnigmaCopilot(
                              mode: 'new_enigma',
                              eventName: _event.get<String>('title') ??
                                  _event.get<String>('name') ??
                                  'Expedição',
                              eventLocation:
                                  _event.get<String>('location') ?? 'Brasil',
                              eventType:
                                  _event.get<String>('eventType') ?? 'classic',
                              phaseTitle: phaseTitle,
                              prompt: promptCtrl.text.trim(),
                              difficulty: difficulty,
                              preferredType: preferredType,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, res);
                      } catch (e) {
                        setModalState(() => isGenerating = false);
                        if (ctx.mounted) {
                          showStudioSnackBar(
                            ctx,
                            e.toString().replaceFirst('Exception: ', ''),
                            isError: true,
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (suggestion != null && mounted) {
      await _openEnigmaEditor(initialAiDraft: suggestion);
    }
  }

  Future<void> _deleteEnigma(ParseObject enigma) async {
    final confirmed = await showStudioConfirmDialog(
      context,
      title: 'Excluir Enigma?',
      message: 'Deseja remover permanentemente este enigma do evento?',
      confirmLabel: 'EXCLUIR',
    );
    if (!confirmed) return;

    try {
      await ref.read(creatorRepositoryProvider).deleteEnigma(enigma.objectId!);
      _hasChanges = true;
      await _loadCockpitData();
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao excluir enigma: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _event.get<String>('title') ?? _event.get<String>('name') ?? 'Evento';
    final status = _event.get<String>('status') ?? 'draft';
    final isOpen = status == 'open';

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _hasChanges) {
          // O caller lê o resultado se precisar, mantemos retorno via Navigator.pop manual no botão.
        }
      },
      child: StudioScaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openEnigmaEditor(),
          backgroundColor: AppColors.amareloVale,
          foregroundColor: Colors.black,
          icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
          label: Text(
            'NOVO ENIGMA',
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
              title: title,
              badgeLabel: _isClassic ? 'EXPEDIÇÃO CLÁSSICA' : 'ACHE & GANHE',
              badgeIcon:
                  _isClassic ? FontAwesomeIcons.compass : FontAwesomeIcons.gem,
              badgeColor:
                  _isClassic ? AppColors.verdeVale : AppColors.amareloVale,
              onBack: () => Navigator.of(context).pop(_hasChanges),
              trailing: StudioCircleIconButton(
                icon: FontAwesomeIcons.penToSquare,
                iconColor: AppColors.amareloVale,
                onTap: () async {
                  final updated = await CreatorEventEditorSheet.show(
                    context,
                    event: _event,
                  );
                  if (updated) {
                    _hasChanges = true;
                    await _loadCockpitData();
                  }
                },
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.amareloVale,
                backgroundColor: EnigmaStudioTokens.surface,
                onRefresh: _loadCockpitData,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                  children: [
                    _buildEventSummaryCard(isOpen),
                    if (_buildModerationBanner() != null) ...[
                      const SizedBox(height: 12),
                      _buildModerationBanner()!,
                    ],
                    if (_analytics != null) ...[
                      const SizedBox(height: 16),
                      _buildAnalyticsCard(),
                    ],
                    const SizedBox(height: 16),
                    if (_isClassic) ...[
                      _buildPhasesSection(),
                      const SizedBox(height: 16),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: StudioSectionTitle(
                            title: _isClassic
                                ? 'Enigmas da Fase'
                                : 'Baús & Enigmas Livres',
                            icon: FontAwesomeIcons.puzzlePiece,
                            trailingLabel: '${_enigmas.length}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: _openEnigmaCopilot,
                          icon: const FaIcon(
                            FontAwesomeIcons.wandMagicSparkles,
                            size: 11,
                            color: AppColors.amareloVale,
                          ),
                          label: Text(
                            'IA',
                            style: GoogleFonts.cinzel(
                              color: AppColors.amareloVale,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.amareloVale,
                          ),
                        ),
                      )
                    else if (_enigmas.isEmpty)
                      _buildEmptyEnigmas()
                    else
                      ..._enigmas.map(_buildEnigmaItemCard),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventSummaryCard(bool isOpen) {
    final location = _event.get<String>('location') ?? 'Local não definido';
    final prize = _event.get<dynamic>('prize')?.toString() ?? 'R\$ 0,00';
    final ticket = _event.get<num>('price')?.toDouble() ?? 0.0;

    return StudioCard(
      borderColor: isOpen
          ? AppColors.verdeVale.withValues(alpha: 0.5)
          : EnigmaStudioTokens.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StudioPill(
                label: isOpen ? 'PUBLICADO' : 'RASCUNHO',
                icon: isOpen
                    ? FontAwesomeIcons.towerBroadcast
                    : FontAwesomeIcons.filePen,
                color: isOpen ? AppColors.verdeVale : AppColors.amareloVale,
              ),
              const SizedBox(width: 8),
              StudioPill(
                label: prize,
                icon: FontAwesomeIcons.trophy,
                color: AppColors.amareloVale,
                useOrbitron: true,
              ),
              const Spacer(),
              GestureDetector(
                onTap: _deleteEvent,
                child: const FaIcon(
                  FontAwesomeIcons.trashCan,
                  size: 14,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.locationDot,
                size: 12,
                color: AppColors.verdeVale,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  location,
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 12.5,
                  ),
                ),
              ),
              Text(
                ticket > 0
                    ? 'Ingresso: R\$ ${ticket.toStringAsFixed(2)}'
                    : 'Ingresso Grátis',
                style: GoogleFonts.orbitron(
                  color: EnigmaStudioTokens.mutedText,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          StudioPrimaryButton(
            label: isOpen ? 'PAUSAR (MOVER P/ RASCUNHO)' : 'PUBLICAR EXPEDIÇÃO',
            icon: isOpen
                ? FontAwesomeIcons.eyeSlash
                : FontAwesomeIcons.rocket,
            backgroundColor: isOpen
                ? EnigmaStudioTokens.surfaceDeep
                : AppColors.verdeVale,
            foregroundColor: Colors.white,
            onPressed: _togglePublish,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _cockpitActionChip(
                label: 'Playtest',
                icon: FontAwesomeIcons.vial,
                color: AppColors.verdeVale,
                onTap: _openPlaytest,
              ),
              _cockpitActionChip(
                label: 'PDF QR',
                icon: FontAwesomeIcons.filePdf,
                color: AppColors.amareloVale,
                onTap: _exportQrPdf,
              ),
              _cockpitActionChip(
                label: 'Duplicar',
                icon: FontAwesomeIcons.copy,
                color: Colors.white,
                onTap: _duplicateEvent,
              ),
              _cockpitActionChip(
                label: 'Link Convite',
                icon: FontAwesomeIcons.shareNodes,
                color: AppColors.verdeVale,
                onTap: _copyInviteLink,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cockpitActionChip({
    required String label,
    required FaIconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: EnigmaStudioTokens.surfaceDeep,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, size: 11.5, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildModerationBanner() {
    final modStatus =
        (_event.get<String>('moderationStatus') ?? 'approved').toLowerCase();
    if (modStatus == 'approved') return null;

    final notes = (_event.get<String>('moderationNotes') ?? '').trim();
    final isBlocked = modStatus == 'rejected' || modStatus == 'suspended';
    final color = isBlocked ? AppColors.danger : AppColors.amareloVale;
    final label = modStatus == 'pending_review'
        ? 'AGUARDANDO REVISÃO DA MODERAÇÃO'
        : (modStatus == 'suspended'
            ? 'EXPEDIÇÃO SUSPENSA PELA MODERAÇÃO'
            : 'EXPEDIÇÃO RECUSADA PELA MODERAÇÃO');

    return StudioCard(
      borderColor: color.withValues(alpha: 0.65),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FaIcon(FontAwesomeIcons.shieldHalved, size: 14, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.cinzel(
                    color: color,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Motivo / Notas: $notes',
              style: GoogleFonts.inter(
                color: Colors.white70,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
          if (isBlocked) ...[
            const SizedBox(height: 10),
            StudioPrimaryButton(
              label: 'REENVIAR PARA ANÁLISE',
              icon: FontAwesomeIcons.paperPlane,
              backgroundColor: AppColors.amareloVale,
              foregroundColor: Colors.black,
              onPressed: _resubmitForReview,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnalyticsCard() {
    final data = _analytics ?? const {};
    final players = (data['playerCount'] as num?)?.toInt() ?? 0;
    final completions = (data['completions'] as num?)?.toInt() ?? 0;
    final netRev = (data['netRevenue'] as num?)?.toDouble() ?? 0.0;
    final commRate = (data['commissionRate'] as num?)?.toDouble() ?? 10.0;
    final perEnigma = (data['perEnigma'] as List<dynamic>? ?? []);

    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StudioSectionTitle(
            title: 'Métricas & Conversão',
            icon: FontAwesomeIcons.chartLine,
            trailingLabel: 'Taxa ${commRate.toStringAsFixed(0)}%',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _miniAnalyticsTile(
                'INSCRITOS',
                '$players',
                AppColors.verdeVale,
              ),
              const SizedBox(width: 8),
              _miniAnalyticsTile(
                'CONCLUÍRAM',
                '$completions',
                AppColors.amareloVale,
              ),
              const SizedBox(width: 8),
              _miniAnalyticsTile(
                'RECEITA LÍQ.',
                'R\$ ${netRev.toStringAsFixed(2)}',
                AppColors.verdeVale,
              ),
            ],
          ),
          if (perEnigma.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(color: EnigmaStudioTokens.border, height: 1),
            const SizedBox(height: 8),
            ...perEnigma.take(6).map((item) {
              final map = Map<String, dynamic>.from(item as Map);
              final solves = (map['solveCount'] as num?)?.toInt() ?? 0;
              final wrongs = (map['wrongAttemptsTotal'] as num?)?.toInt() ?? 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(
                      '#${map['order'] ?? 1}',
                      style: GoogleFonts.orbitron(
                        color: AppColors.amareloVale,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (map['title'] ?? 'Enigma').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Text(
                      '$solves acertos • $wrongs erros',
                      style: GoogleFonts.orbitron(
                        color: EnigmaStudioTokens.mutedText,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _miniAnalyticsTile(String label, String value, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: EnigmaStudioTokens.surfaceDeep,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cinzel(
                color: EnigmaStudioTokens.mutedText,
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.orbitron(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhasesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: StudioSectionTitle(
                title: 'Trilha de Fases',
                icon: FontAwesomeIcons.layerGroup,
                trailingLabel: '${_phases.length}',
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () => _showPhaseEditor(),
              icon: const FaIcon(
                FontAwesomeIcons.plus,
                size: 11,
                color: AppColors.amareloVale,
              ),
              label: Text(
                'NOVA FASE',
                style: GoogleFonts.cinzel(
                  color: AppColors.amareloVale,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_phases.isEmpty)
          StudioCard(
            onTap: () => _showPhaseEditor(),
            child: Row(
              children: [
                const StudioIconBadge(
                  icon: FontAwesomeIcons.layerGroup,
                  color: AppColors.amareloVale,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nenhuma fase criada ainda. Toque para adicionar a Fase 1.',
                    style: GoogleFonts.inter(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _phases.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final phase = _phases[index];
                final pid = phase.objectId!;
                final selected = pid == _selectedPhaseId;
                final order = phase.get<num>('order')?.toInt() ?? (index + 1);
                final isBlocked = phase.get<bool>('isBlocked') == true;

                return GestureDetector(
                  onTap: () => _selectPhase(pid),
                  onLongPress: () => _showPhaseActions(phase),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.verdeVale.withValues(alpha: 0.22)
                          : EnigmaStudioTokens.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? AppColors.verdeVale
                            : EnigmaStudioTokens.border,
                        width: selected ? 1.5 : 1.1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FaIcon(
                          isBlocked
                              ? FontAwesomeIcons.lock
                              : FontAwesomeIcons.flagCheckered,
                          size: 11,
                          color: isBlocked
                              ? AppColors.danger
                              : (selected
                                  ? AppColors.amareloVale
                                  : EnigmaStudioTokens.mutedText),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'FASE $order',
                          style: GoogleFonts.cinzel(
                            color: selected ? Colors.white : Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => _showPhaseActions(phase),
                            child: const FaIcon(
                              FontAwesomeIcons.ellipsisVertical,
                              size: 12,
                              color: AppColors.amareloVale,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  void _showPhaseActions(ParseObject phase) {
    final order = phase.get<num>('order')?.toInt() ?? 1;
    showModalBottomSheet(
      context: context,
      backgroundColor: EnigmaStudioTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text(
              'FASE $order',
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const FaIcon(
                FontAwesomeIcons.penToSquare,
                color: AppColors.verdeVale,
                size: 16,
              ),
              title: Text(
                'Editar Fase',
                style: GoogleFonts.inter(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showPhaseEditor(phase: phase);
              },
            ),
            ListTile(
              leading: const FaIcon(
                FontAwesomeIcons.trashCan,
                color: AppColors.danger,
                size: 16,
              ),
              title: Text(
                'Excluir Fase',
                style: GoogleFonts.inter(color: AppColors.danger),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _deletePhase(phase);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyEnigmas() {
    return StudioCard(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      child: Column(
        children: [
          const StudioIconBadge(
            icon: FontAwesomeIcons.scroll,
            color: AppColors.amareloVale,
            size: 52,
            iconSize: 22,
          ),
          const SizedBox(height: 14),
          Text(
            'NENHUM ENIGMA AINDA',
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Toque em "Novo Enigma" abaixo ou use a IA para gerar charadas, GPS ou QR Codes.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: EnigmaStudioTokens.mutedText,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _openEnigmaCopilot,
            icon: const FaIcon(
              FontAwesomeIcons.wandMagicSparkles,
              size: 13,
              color: AppColors.amareloVale,
            ),
            label: Text(
              'GERAR ENIGMA COM IA',
              style: GoogleFonts.cinzel(
                color: AppColors.amareloVale,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: AppColors.amareloVale.withValues(alpha: 0.5),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnigmaItemCard(ParseObject enigma) {
    final order = enigma.get<num>('order')?.toInt() ?? 1;
    final type = (enigma.get<String>('type') ?? 'text').toLowerCase();
    final title = enigma.get<String>('title') ?? '';
    final instruction = enigma.get<String>('instruction') ?? '';
    final code = enigma.get<String>('code') ?? '';
    final prize = enigma.get<dynamic>('prize')?.toString() ?? '0';
    final hasCompass = enigma.get<bool>('hasAr') == true ||
        enigma.get<bool>('hasCompass') == true;
    final hasMap = enigma.get<bool>('hasMap') == true;
    final hasRadar = enigma.get<bool>('hasRadar') == true;
    final hintsCount = (enigma.get<List<dynamic>>('linkedHints') ?? []).length;

    FaIconData typeIcon;
    String typeLabel;
    Color typeColor;
    switch (type) {
      case 'gps':
        typeIcon = FontAwesomeIcons.locationDot;
        typeLabel = 'GPS';
        typeColor = AppColors.verdeVale;
        break;
      case 'qrcode':
        typeIcon = FontAwesomeIcons.qrcode;
        typeLabel = 'QR CODE';
        typeColor = AppColors.amareloVale;
        break;
      case 'photo':
        typeIcon = FontAwesomeIcons.camera;
        typeLabel = 'FOTO';
        typeColor = AppColors.info;
        break;
      case 'audio':
        typeIcon = FontAwesomeIcons.headphones;
        typeLabel = 'ÁUDIO';
        typeColor = AppColors.amareloVale;
        break;
      default:
        typeIcon = FontAwesomeIcons.scroll;
        typeLabel = 'CHARADA';
        typeColor = AppColors.verdeVale;
    }

    return StudioCard(
      margin: const EdgeInsets.only(bottom: 12),
      onTap: () => _openEnigmaEditor(enigma: enigma),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: EnigmaStudioTokens.surfaceDeep,
                  border: Border.all(
                    color: AppColors.amareloVale.withValues(alpha: 0.5),
                  ),
                ),
                child: Center(
                  child: Text(
                    '#$order',
                    style: GoogleFonts.orbitron(
                      color: AppColors.amareloVale,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              StudioPill(label: typeLabel, icon: typeIcon, color: typeColor),
              if (!_isClassic && prize != '0' && prize.isNotEmpty) ...[
                const SizedBox(width: 6),
                StudioPill(
                  label: 'R\$ $prize',
                  icon: FontAwesomeIcons.coins,
                  color: AppColors.amareloVale,
                  useOrbitron: true,
                ),
              ],
              const Spacer(),
              if (hasCompass)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: FaIcon(
                    FontAwesomeIcons.eye,
                    size: 12,
                    color: AppColors.amareloVale,
                  ),
                ),
              if (hasMap)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: FaIcon(
                    FontAwesomeIcons.mapLocationDot,
                    size: 12,
                    color: AppColors.verdeVale,
                  ),
                ),
              if (hasRadar)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: FaIcon(
                    FontAwesomeIcons.satelliteDish,
                    size: 12,
                    color: AppColors.info,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title.isNotEmpty
                ? title
                : (instruction.isNotEmpty ? instruction : 'Enigma #$order'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          if (title.isNotEmpty && instruction.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              instruction,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: EnigmaStudioTokens.mutedText,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(color: EnigmaStudioTokens.border, height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              FaIcon(
                FontAwesomeIcons.lightbulb,
                size: 11,
                color: hintsCount > 0
                    ? AppColors.amareloVale
                    : EnigmaStudioTokens.mutedText,
              ),
              const SizedBox(width: 5),
              Text(
                '$hintsCount ${hintsCount == 1 ? 'pista' : 'pistas'}',
                style: GoogleFonts.inter(
                  color: EnigmaStudioTokens.mutedText,
                  fontSize: 11.5,
                ),
              ),
              const Spacer(),
              _miniAction(
                icon: FontAwesomeIcons.eye,
                label: 'Preview',
                color: AppColors.verdeVale,
                onTap: () => CreatorEnigmaPreviewSheet.show(
                  context,
                  enigma: enigma,
                  eventType: _event.get<String>('eventType') ?? 'classic',
                ),
              ),
              if (type == 'qrcode' && code.isNotEmpty) ...[
                const SizedBox(width: 8),
                _miniAction(
                  icon: FontAwesomeIcons.qrcode,
                  label: 'QR',
                  color: AppColors.amareloVale,
                  onTap: () => CreatorEnigmaPreviewSheet.showQrCodeDialog(
                    context,
                    code: code,
                    title: title,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              _miniAction(
                icon: FontAwesomeIcons.trashCan,
                label: 'Excluir',
                color: AppColors.danger,
                onTap: () => _deleteEnigma(enigma),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniAction({
    required FaIconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, size: 11, color: color),
            const SizedBox(width: 5),
            Text(
              label.toUpperCase(),
              style: GoogleFonts.cinzel(
                color: color,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
