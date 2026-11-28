import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_event_cockpit_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Fluxo em etapas para criação completa de expedições com IA Gemini:
/// Etapa 1 (Briefing) -> Etapa 2 (Revisão e Edição do Roteiro) -> Criação no Estúdio.
class CreatorAiForgeScreen extends ConsumerStatefulWidget {
  const CreatorAiForgeScreen({super.key});

  @override
  ConsumerState<CreatorAiForgeScreen> createState() =>
      _CreatorAiForgeScreenState();
}

class _CreatorAiForgeScreenState extends ConsumerState<CreatorAiForgeScreen> {
  final _briefingFormKey = GlobalKey<FormState>();

  // Etapa 1 — Controllers e parâmetros do Briefing
  final _themeCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _prizeCtrl = TextEditingController(text: '250.00');
  final _ticketCtrl = TextEditingController(text: '0.00');

  String _eventType = 'classic';
  String _difficulty = 'Média';
  String _narrativeTone = 'Aventura Épica Vale';
  int _phasesCount = 2;
  int _enigmasCount = 3;
  final Set<String> _enigmaStyles = {'text', 'qrcode'};
  bool _enableTools = true;

  bool _isGenerating = false;
  bool _isSaving = false;
  int _currentStage = 0; // 0 = Briefing, 1 = Revisão IA

  // Etapa 2 — Controllers e estado editável do blueprint
  Map<String, dynamic>? _blueprint;
  final _reviewTitleCtrl = TextEditingController();
  final _reviewDescCtrl = TextEditingController();
  int? _refiningPhaseIdx;
  int? _refiningEnigmaIdx;

  static const _tones = <String>[
    'Aventura Épica Vale',
    'Investigação & Mistério',
    'Cultura Local & História',
    'Dinâmico para Marcas',
  ];

  @override
  void dispose() {
    _themeCtrl.dispose();
    _locationCtrl.dispose();
    _prizeCtrl.dispose();
    _ticketCtrl.dispose();
    _reviewTitleCtrl.dispose();
    _reviewDescCtrl.dispose();
    super.dispose();
  }

  double _parseMoney(String text) {
    final cleaned = text
        .replaceAll('R\$', '')
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .trim();
    return double.tryParse(cleaned) ?? 0.0;
  }

  void _applyPreset(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      switch (key) {
        case 'historico':
          _eventType = 'classic';
          _phasesCount = 2;
          _enigmasCount = 3;
          _narrativeTone = 'Cultura Local & História';
          _themeCtrl.text =
              'Mistério nos pontos históricos e praças centrais da cidade, conectando marcos locais a um segredo antigo.';
          _enigmaStyles
            ..clear()
            ..addAll(['text', 'gps']);
          _enableTools = true;
          break;
        case 'shopping':
          _eventType = 'find_and_win';
          _enigmasCount = 4;
          _narrativeTone = 'Dinâmico para Marcas';
          _themeCtrl.text =
              'Caçada relâmpago com placas QR em vitrines e áreas de convivência de um shopping center, com pistas divertidas.';
          _enigmaStyles
            ..clear()
            ..addAll(['qrcode', 'text']);
          _enableTools = false;
          break;
        case 'parque':
          _eventType = 'classic';
          _phasesCount = 2;
          _enigmasCount = 2;
          _narrativeTone = 'Aventura Épica Vale';
          _themeCtrl.text =
              'Expedição ao ar livre em parque ecológico com pistas sobre fauna, trilhas e marcos do parque até o baú final.';
          _enigmaStyles
            ..clear()
            ..addAll(['gps', 'text']);
          _enableTools = true;
          break;
        case 'marca':
          _eventType = 'find_and_win';
          _enigmasCount = 3;
          _narrativeTone = 'Dinâmico para Marcas';
          _themeCtrl.text =
              'Ativação promocional para inauguração de loja e engajamento de clientes nas redes sociais com prêmios instantâneos.';
          _enigmaStyles
            ..clear()
            ..addAll(['qrcode', 'text']);
          _enableTools = false;
          break;
      }
    });
  }

  Future<void> _generateBlueprint() async {
    if (!_briefingFormKey.currentState!.validate()) return;
    if (_enigmaStyles.isEmpty) {
      showStudioSnackBar(
        context,
        'Selecione pelo menos um estilo de enigma.',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isGenerating = true);

    try {
      final repo = ref.read(creatorRepositoryProvider);
      final blueprint = await repo.generateEventBlueprint(
        theme: _themeCtrl.text.trim(),
        location: _locationCtrl.text.trim().isEmpty
            ? 'Brasil'
            : _locationCtrl.text.trim(),
        eventType: _eventType,
        phasesCount: _phasesCount,
        enigmasCount: _enigmasCount,
        difficulty: _difficulty,
        prize: _prizeCtrl.text.trim().isEmpty
            ? '250.00'
            : _prizeCtrl.text.trim(),
        ticketPrice: _parseMoney(_ticketCtrl.text),
        narrativeTone: _narrativeTone,
        enigmaStyles: _enigmaStyles.toList(),
        enableTools: _enableTools,
      );

      if (!mounted) return;
      _reviewTitleCtrl.text = (blueprint['title'] ?? '').toString();
      _reviewDescCtrl.text = (blueprint['description'] ?? '').toString();

      setState(() {
        _blueprint = blueprint;
        _currentStage = 1;
        _isGenerating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      showStudioSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _refineSingleEnigma(int phaseIdx, int enigmaIdx) async {
    final bp = _blueprint;
    if (bp == null) return;
    final phases = bp['phases'] as List<dynamic>;
    final phaseMap = Map<String, dynamic>.from(phases[phaseIdx] as Map);
    final enigmas = phaseMap['enigmas'] as List<dynamic>;
    final enigmaMap = Map<String, dynamic>.from(enigmas[enigmaIdx] as Map);

    final instructionCtrl = TextEditingController();
    final promptExtra = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: EnigmaStudioTokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: EnigmaStudioTokens.border, width: 1.2),
        ),
        title: Row(
          children: [
            const StudioIconBadge(
              icon: FontAwesomeIcons.wandMagicSparkles,
              color: AppColors.amareloVale,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'REFINAR COM IA',
                style: GoogleFonts.cinzel(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'O que você quer ajustar neste enigma?',
              style: GoogleFonts.inter(
                color: EnigmaStudioTokens.mutedText,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 12),
            StudioTextField(
              controller: instructionCtrl,
              label: 'Instrução de Ajuste',
              hint:
                  'Ex: Deixar mais poético, mudar para QR Code ou facilitar a resposta',
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'CANCELAR',
              style: GoogleFonts.cinzel(color: EnigmaStudioTokens.mutedText),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () =>
                Navigator.pop(ctx, instructionCtrl.text.trim()),
            icon: const FaIcon(FontAwesomeIcons.wandMagicSparkles, size: 12),
            label: const Text('REFINAR'),
          ),
        ],
      ),
    );

    if (promptExtra == null) return;

    setState(() {
      _refiningPhaseIdx = phaseIdx;
      _refiningEnigmaIdx = enigmaIdx;
    });

    try {
      final repo = ref.read(creatorRepositoryProvider);
      final suggestion = await repo.generateEnigmaCopilot(
        mode: 'improve_enigma',
        eventName: _reviewTitleCtrl.text.trim(),
        eventLocation: (bp['location'] ?? _locationCtrl.text).toString(),
        eventType: (bp['eventType'] ?? _eventType).toString(),
        phaseTitle: (phaseMap['title'] ?? '').toString(),
        prompt: promptExtra,
        existingTitle: (enigmaMap['title'] ?? '').toString(),
        existingInstruction: (enigmaMap['instruction'] ?? '').toString(),
        existingCode: (enigmaMap['code'] ?? '').toString(),
        difficulty: (enigmaMap['difficulty'] ?? 'MÉDIA').toString(),
        preferredType: (enigmaMap['type'] ?? 'text').toString(),
      );

      if (!mounted) return;
      suggestion['order'] = enigmaMap['order'] ?? (enigmaIdx + 1);
      if (enigmaMap['prize'] != null) {
        suggestion['prize'] = enigmaMap['prize'];
      }
      setState(() {
        enigmas[enigmaIdx] = suggestion;
        phaseMap['enigmas'] = enigmas;
        phases[phaseIdx] = phaseMap;
        _refiningPhaseIdx = null;
        _refiningEnigmaIdx = null;
      });
      showStudioSnackBar(context, 'Enigma refinado pela IA!');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _refiningPhaseIdx = null;
        _refiningEnigmaIdx = null;
      });
      showStudioSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _commitBlueprint() async {
    final bp = _blueprint;
    if (bp == null) return;

    if (_reviewTitleCtrl.text.trim().isEmpty) {
      showStudioSnackBar(
        context,
        'Informe um título para a expedição.',
        isError: true,
      );
      return;
    }

    bp['title'] = _reviewTitleCtrl.text.trim();
    bp['description'] = _reviewDescCtrl.text.trim();

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(creatorRepositoryProvider);
      final eventId = await repo.commitAiEventBlueprint(bp);

      if (!mounted) return;
      showStudioSnackBar(
        context,
        'Expedição salva como rascunho no Estúdio!',
      );

      final events = await repo.fetchEvents();
      final idx = events.indexWhere((e) => e.objectId == eventId);
      if (!mounted) return;

      if (idx != -1) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => CreatorEventCockpitScreen(event: events[idx]),
          ),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showStudioSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StudioScaffold(
      body: Column(
        children: [
          StudioGlassHeader(
            title: _currentStage == 0 ? 'FORJA COM IA' : 'REVISAR ROTEIRO IA',
            badgeLabel: 'GEMINI ARCHITECT',
            badgeIcon: FontAwesomeIcons.wandMagicSparkles,
            badgeColor: AppColors.amareloVale,
          ),
          _buildStageBar(),
          Expanded(
            child: _currentStage == 0
                ? _buildBriefingStage()
                : _buildReviewStage(),
          ),
        ],
      ),
    );
  }

  Widget _buildStageBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: const BoxDecoration(
        color: EnigmaStudioTokens.bg,
        border: Border(
          bottom: BorderSide(color: EnigmaStudioTokens.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          _stageStepPill(1, 'BRIEFING', _currentStage == 0, _currentStage > 0),
          Expanded(
            child: Container(
              height: 1.5,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: _currentStage >= 1
                  ? AppColors.verdeVale
                  : EnigmaStudioTokens.border,
            ),
          ),
          _stageStepPill(2, 'REVISÃO', _currentStage == 1, false),
          Expanded(
            child: Container(
              height: 1.5,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: EnigmaStudioTokens.border,
            ),
          ),
          _stageStepPill(3, 'COCKPIT', false, false),
        ],
      ),
    );
  }

  Widget _stageStepPill(int num, String label, bool active, bool done) {
    final Color accent = done
        ? AppColors.verdeVale
        : (active ? AppColors.amareloVale : EnigmaStudioTokens.mutedText);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active || done
            ? accent.withValues(alpha: 0.14)
            : EnigmaStudioTokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active || done ? accent : EnigmaStudioTokens.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done)
            FaIcon(FontAwesomeIcons.check, size: 9.5, color: accent)
          else
            Text(
              '$num',
              style: GoogleFonts.orbitron(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.cinzel(
              color: active || done ? Colors.white : EnigmaStudioTokens.mutedText,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBriefingStage() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      child: Form(
        key: _briefingFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudioCard(
              borderColor: AppColors.amareloVale.withValues(alpha: 0.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StudioSectionTitle(
                    title: 'Inspiração Rápida',
                    icon: FontAwesomeIcons.bolt,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _presetChip('historico', 'Centro Histórico', FontAwesomeIcons.landmark),
                      _presetChip('shopping', 'Shopping QR', FontAwesomeIcons.bagShopping),
                      _presetChip('parque', 'Parque GPS', FontAwesomeIcons.tree),
                      _presetChip('marca', 'Ativação Marca', FontAwesomeIcons.bullhorn),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StudioSectionTitle(
                    title: 'Briefing da Expedição',
                    icon: FontAwesomeIcons.scroll,
                  ),
                  const SizedBox(height: 14),
                  StudioTextField(
                    controller: _themeCtrl,
                    label: 'Tema / Ideia Central *',
                    hint:
                        'Descreva o cenário, história, público ou pontos da cidade que deseja envolver...',
                    icon: FontAwesomeIcons.wandMagicSparkles,
                    iconColor: AppColors.amareloVale,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Descreva a ideia da caçada para a IA gerar.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  StudioTextField(
                    controller: _locationCtrl,
                    label: 'Cidade / Região *',
                    hint: 'Ex: Canaã dos Carajás - PA',
                    icon: FontAwesomeIcons.locationDot,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Informe a cidade ou local da expedição.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: StudioTextField(
                          controller: _prizeCtrl,
                          label: 'Prêmio Total (R\$)',
                          icon: FontAwesomeIcons.trophy,
                          iconColor: AppColors.amareloVale,
                          useOrbitron: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StudioTextField(
                          controller: _ticketCtrl,
                          label: 'Ingresso (R\$)',
                          hint: '0.00 = Grátis',
                          icon: FontAwesomeIcons.ticket,
                          useOrbitron: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StudioSectionTitle(
                    title: 'Estrutura & Mecânica',
                    icon: FontAwesomeIcons.sliders,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _modeTile(
                          id: 'classic',
                          title: 'CLÁSSICO',
                          subtitle: 'Fases em sequência',
                          icon: FontAwesomeIcons.compass,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _modeTile(
                          id: 'find_and_win',
                          title: 'ACHE & GANHE',
                          subtitle: 'Baús simultâneos',
                          icon: FontAwesomeIcons.gem,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (_eventType == 'classic') ...[
                        Expanded(
                          child: _stepperBox(
                            label: 'FASES',
                            value: _phasesCount,
                            min: 1,
                            max: 5,
                            onChanged: (v) => setState(() => _phasesCount = v),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: _stepperBox(
                          label: _eventType == 'classic'
                              ? 'ENIGMAS / FASE'
                              : 'TOTAL DE BAÚS',
                          value: _enigmasCount,
                          min: 1,
                          max: 5,
                          onChanged: (v) => setState(() => _enigmasCount = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'DIFICULDADE',
                    style: GoogleFonts.cinzel(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Fácil', 'Média', 'Difícil'].map((d) {
                      final sel = _difficulty == d;
                      return ChoiceChip(
                        label: Text(
                          d.toUpperCase(),
                          style: GoogleFonts.cinzel(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: sel ? Colors.black : Colors.white70,
                          ),
                        ),
                        selected: sel,
                        selectedColor: AppColors.amareloVale,
                        backgroundColor: EnigmaStudioTokens.surfaceDeep,
                        onSelected: (_) => setState(() => _difficulty = d),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'ESTILOS DE DESAFIO',
                    style: GoogleFonts.cinzel(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _styleFilterChip('text', 'Charada / Texto', FontAwesomeIcons.font),
                      _styleFilterChip('qrcode', 'QR Code Físico', FontAwesomeIcons.qrcode),
                      _styleFilterChip('gps', 'Local / GPS', FontAwesomeIcons.locationDot),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'TOM NARRATIVO',
                    style: GoogleFonts.cinzel(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _tones.map((t) {
                      final sel = _narrativeTone == t;
                      return ChoiceChip(
                        label: Text(
                          t,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: sel ? Colors.black : Colors.white70,
                          ),
                        ),
                        selected: sel,
                        selectedColor: AppColors.verdeVale,
                        backgroundColor: EnigmaStudioTokens.surfaceDeep,
                        onSelected: (_) => setState(() => _narrativeTone = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _enableTools,
                    activeThumbColor: AppColors.amareloVale,
                    title: Text(
                      'Sugerir Ferramentas Táticas (AR, Mapa e Radar)',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'A IA ativa Visão AR, Mapa ou Radar nos enigmas de exploração.',
                      style: GoogleFonts.inter(
                        color: EnigmaStudioTokens.mutedText,
                        fontSize: 11,
                      ),
                    ),
                    onChanged: (v) => setState(() => _enableTools = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_isGenerating)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: StudioCard(
                  borderColor: AppColors.amareloVale.withValues(alpha: 0.4),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.amareloVale,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Forjando narrativa, fases, enigmas, respostas e dicas progressivas com Gemini...',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            StudioPrimaryButton(
              label: _isGenerating ? 'FORJANDO...' : 'GERAR EXPEDIÇÃO COM IA',
              icon: FontAwesomeIcons.wandMagicSparkles,
              backgroundColor: AppColors.amareloVale,
              foregroundColor: Colors.black,
              isLoading: _isGenerating,
              onPressed: _generateBlueprint,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewStage() {
    final bp = _blueprint!;
    final phases = (bp['phases'] as List<dynamic>);
    int totalEnigmas = 0;
    int totalHints = 0;
    for (final p in phases) {
      final enList = (p['enigmas'] as List<dynamic>? ?? []);
      totalEnigmas += enList.length;
      for (final en in enList) {
        totalHints += (en['hints'] as List<dynamic>? ?? []).length;
      }
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _summaryChip('${phases.length} Fases', AppColors.verdeVale),
                    const SizedBox(width: 8),
                    _summaryChip('$totalEnigmas Enigmas', AppColors.amareloVale),
                    const SizedBox(width: 8),
                    _summaryChip('$totalHints Dicas', const Color(0xFF00A4B4)),
                  ],
                ),
                const SizedBox(height: 14),
                StudioCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const StudioSectionTitle(
                        title: 'Identidade da Expedição',
                        icon: FontAwesomeIcons.scroll,
                      ),
                      const SizedBox(height: 12),
                      StudioTextField(
                        controller: _reviewTitleCtrl,
                        label: 'Título do Evento',
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: 12),
                      StudioTextField(
                        controller: _reviewDescCtrl,
                        label: 'Narrativa & Regras',
                        maxLines: 4,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ...phases.asMap().entries.map((entry) {
                  final pIdx = entry.key;
                  final phase = Map<String, dynamic>.from(entry.value as Map);
                  final enigmas = (phase['enigmas'] as List<dynamic>? ?? []);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: StudioSectionTitle(
                              title: _eventType == 'classic'
                                  ? 'Fase ${pIdx + 1}: ${phase['title'] ?? ''}'
                                  : 'Baús da Expedição',
                              icon: FontAwesomeIcons.layerGroup,
                              trailingLabel: '${enigmas.length}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...enigmas.asMap().entries.map((enEntry) {
                        final eIdx = enEntry.key;
                        final en = Map<String, dynamic>.from(enEntry.value as Map);
                        return _buildEditableEnigmaCard(pIdx, eIdx, phase, en);
                      }),
                      const SizedBox(height: 12),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: EnigmaStudioTokens.surface,
            border: Border(
              top: BorderSide(color: EnigmaStudioTokens.border, width: 1.2),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                OutlinedButton(
                  onPressed: _isSaving
                      ? null
                      : () => setState(() => _currentStage = 0),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: EnigmaStudioTokens.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                  ),
                  child: Text(
                    'BRIEFING',
                    style: GoogleFonts.cinzel(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StudioPrimaryButton(
                    label: _isSaving
                        ? 'CRIANDO RASCUNHO...'
                        : 'SALVAR NO ESTÚDIO',
                    icon: FontAwesomeIcons.check,
                    backgroundColor: AppColors.verdeVale,
                    isLoading: _isSaving,
                    onPressed: _commitBlueprint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditableEnigmaCard(
    int phaseIdx,
    int enigmaIdx,
    Map<String, dynamic> phase,
    Map<String, dynamic> enigma,
  ) {
    final bool isRefining =
        _refiningPhaseIdx == phaseIdx && _refiningEnigmaIdx == enigmaIdx;
    final String type = (enigma['type'] ?? 'text').toString();
    final String title = (enigma['title'] ?? 'Enigma').toString();
    final String instruction = (enigma['instruction'] ?? '').toString();
    final String code = (enigma['code'] ?? '').toString();
    final List<dynamic> accepted =
        (enigma['acceptedAnswers'] as List<dynamic>? ?? []);
    final List<dynamic> hints = (enigma['hints'] as List<dynamic>? ?? []);
    final bool hasAr = enigma['hasAr'] == true;
    final bool hasMap = enigma['hasMap'] == true;
    final bool hasRadar = enigma['hasRadar'] == true;

    return StudioCard(
      margin: const EdgeInsets.only(bottom: 12),
      borderColor: isRefining
          ? AppColors.amareloVale.withValues(alpha: 0.65)
          : EnigmaStudioTokens.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StudioPill(
                label: '#${enigma['order'] ?? (enigmaIdx + 1)}',
                color: AppColors.amareloVale,
                useOrbitron: true,
              ),
              const SizedBox(width: 6),
              StudioPill(
                label: type == 'qrcode'
                    ? 'QR CODE'
                    : (type == 'gps' ? 'GPS' : 'CHARADA'),
                color: AppColors.verdeVale,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Refinar enigma com IA',
                onPressed: isRefining
                    ? null
                    : () => _refineSingleEnigma(phaseIdx, enigmaIdx),
                icon: isRefining
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.amareloVale,
                        ),
                      )
                    : const FaIcon(
                        FontAwesomeIcons.wandMagicSparkles,
                        color: AppColors.amareloVale,
                        size: 14,
                      ),
              ),
              IconButton(
                tooltip: 'Editar campos deste enigma',
                onPressed: () =>
                    _openEnigmaDraftEditor(phaseIdx, enigmaIdx, enigma),
                icon: const FaIcon(
                  FontAwesomeIcons.penToSquare,
                  color: Colors.white70,
                  size: 14,
                ),
              ),
              if ((phase['enigmas'] as List).length > 1)
                IconButton(
                  tooltip: 'Remover enigma',
                  onPressed: () {
                    setState(() {
                      (phase['enigmas'] as List).removeAt(enigmaIdx);
                    });
                  },
                  icon: const FaIcon(
                    FontAwesomeIcons.trashCan,
                    color: AppColors.danger,
                    size: 13,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: GoogleFonts.cinzel(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            instruction,
            style: GoogleFonts.inter(
              color: Colors.white70,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: EnigmaStudioTokens.surfaceDeep,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: EnigmaStudioTokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RESPOSTA / CÓDIGO: $code',
                  style: GoogleFonts.orbitron(
                    color: AppColors.amareloVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (accepted.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Aceitas: ${accepted.join(', ')}',
                    style: GoogleFonts.inter(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasAr || hasMap || hasRadar) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                if (hasAr)
                  const StudioPill(
                    label: 'AR',
                    icon: FontAwesomeIcons.eye,
                    color: AppColors.amareloVale,
                  ),
                if (hasMap)
                  const StudioPill(
                    label: 'MAPA',
                    icon: FontAwesomeIcons.mapLocationDot,
                    color: Color(0xFF00A4B4),
                  ),
                if (hasRadar)
                  const StudioPill(
                    label: 'RADAR',
                    icon: FontAwesomeIcons.satelliteDish,
                    color: AppColors.verdeVale,
                  ),
              ],
            ),
          ],
          if (hints.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'PISTAS SUGERIDAS (${hints.length})',
              style: GoogleFonts.cinzel(
                color: AppColors.amareloVale,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 6),
            ...hints.asMap().entries.map((hEntry) {
              final h = Map<String, dynamic>.from(hEntry.value as Map);
              final price = (h['price'] as num?)?.toDouble() ?? 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      price <= 0
                          ? 'GRÁTIS'
                          : 'R\$ ${price.toStringAsFixed(2)}',
                      style: GoogleFonts.orbitron(
                        color: price <= 0
                            ? AppColors.verdeVale
                            : AppColors.amareloVale,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (h['description'] ?? '').toString(),
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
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

  Future<void> _openEnigmaDraftEditor(
    int phaseIdx,
    int enigmaIdx,
    Map<String, dynamic> enigma,
  ) async {
    final titleCtrl =
        TextEditingController(text: (enigma['title'] ?? '').toString());
    final instCtrl =
        TextEditingController(text: (enigma['instruction'] ?? '').toString());
    final codeCtrl =
        TextEditingController(text: (enigma['code'] ?? '').toString());
    final accCtrl = TextEditingController(
      text: ((enigma['acceptedAnswers'] as List<dynamic>?) ?? []).join(', '),
    );
    String type = (enigma['type'] ?? 'text').toString();
    bool hasAr = enigma['hasAr'] == true;
    bool hasMap = enigma['hasMap'] == true;
    bool hasRadar = enigma['hasRadar'] == true;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 22 + bottomInset),
            decoration: const BoxDecoration(
              color: EnigmaStudioTokens.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(
                top: BorderSide(color: EnigmaStudioTokens.border, width: 1.3),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'EDITAR RASCUNHO DO ENIGMA',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cinzel(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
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
                              color: type == opt.$1
                                  ? Colors.black
                                  : Colors.white70,
                            ),
                          ),
                          selected: type == opt.$1,
                          selectedColor: AppColors.amareloVale,
                          backgroundColor: EnigmaStudioTokens.surfaceDeep,
                          onSelected: (_) =>
                              setModalState(() => type = opt.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  StudioTextField(controller: titleCtrl, label: 'Título'),
                  const SizedBox(height: 12),
                  StudioTextField(
                    controller: instCtrl,
                    label: 'Enunciado / Charada',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  StudioTextField(controller: codeCtrl, label: 'Código / Resposta'),
                  const SizedBox(height: 12),
                  StudioTextField(
                    controller: accCtrl,
                    label: 'Respostas Aceitas (separadas por vírgula)',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('Visão AR'),
                        selected: hasAr,
                        onSelected: (v) => setModalState(() => hasAr = v),
                      ),
                      FilterChip(
                        label: const Text('Mapa'),
                        selected: hasMap,
                        onSelected: (v) => setModalState(() => hasMap = v),
                      ),
                      FilterChip(
                        label: const Text('Radar'),
                        selected: hasRadar,
                        onSelected: (v) => setModalState(() => hasRadar = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  StudioPrimaryButton(
                    label: 'APLICAR AJUSTES',
                    icon: FontAwesomeIcons.check,
                    backgroundColor: AppColors.verdeVale,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (saved == true && mounted) {
      final bp = _blueprint!;
      final phases = bp['phases'] as List<dynamic>;
      final phase = Map<String, dynamic>.from(phases[phaseIdx] as Map);
      final enigmas = List<dynamic>.from(phase['enigmas'] as List<dynamic>);
      final updated = Map<String, dynamic>.from(enigma);
      updated['title'] = titleCtrl.text.trim();
      updated['instruction'] = instCtrl.text.trim();
      updated['code'] = codeCtrl.text.trim();
      updated['acceptedAnswers'] = accCtrl.text
          .split(RegExp(r'[,;\n]+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      updated['type'] = type;
      updated['hasAr'] = hasAr;
      updated['hasMap'] = hasMap;
      updated['hasRadar'] = hasRadar;
      setState(() {
        enigmas[enigmaIdx] = updated;
        phase['enigmas'] = enigmas;
        phases[phaseIdx] = phase;
      });
    }
  }

  Widget _presetChip(String key, String label, FaIconData icon) {
    return GestureDetector(
      onTap: () => _applyPreset(key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: EnigmaStudioTokens.surfaceDeep,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.amareloVale.withValues(alpha: 0.38),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, size: 11, color: AppColors.amareloVale),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeTile({
    required String id,
    required String title,
    required String subtitle,
    required FaIconData icon,
  }) {
    final sel = _eventType == id;
    return GestureDetector(
      onTap: () => setState(() => _eventType = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: sel
              ? AppColors.verdeVale.withValues(alpha: 0.16)
              : EnigmaStudioTokens.surfaceDeep,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: sel ? AppColors.verdeVale : EnigmaStudioTokens.border,
            width: sel ? 1.4 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FaIcon(
              icon,
              size: 14,
              color: sel ? AppColors.amareloVale : EnigmaStudioTokens.mutedText,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                color: EnigmaStudioTokens.mutedText,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperBox({
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: EnigmaStudioTokens.surfaceDeep,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EnigmaStudioTokens.border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.cinzel(
              color: EnigmaStudioTokens.mutedText,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: value > min ? () => onChanged(value - 1) : null,
                icon: const FaIcon(FontAwesomeIcons.minus, size: 12),
                color: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              Text(
                '$value',
                style: GoogleFonts.orbitron(
                  color: AppColors.amareloVale,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                onPressed: value < max ? () => onChanged(value + 1) : null,
                icon: const FaIcon(FontAwesomeIcons.plus, size: 12),
                color: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _styleFilterChip(String id, String label, FaIconData icon) {
    final sel = _enigmaStyles.contains(id);
    return FilterChip(
      avatar: FaIcon(
        icon,
        size: 11,
        color: sel ? Colors.black : AppColors.verdeVale,
      ),
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: sel ? Colors.black : Colors.white,
        ),
      ),
      selected: sel,
      selectedColor: AppColors.amareloVale,
      checkmarkColor: Colors.black,
      backgroundColor: EnigmaStudioTokens.surfaceDeep,
      onSelected: (checked) {
        setState(() {
          if (checked) {
            _enigmaStyles.add(id);
          } else {
            _enigmaStyles.remove(id);
          }
        });
      },
    );
  }

  Widget _summaryChip(String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.orbitron(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
