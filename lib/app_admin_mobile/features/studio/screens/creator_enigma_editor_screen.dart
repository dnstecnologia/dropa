import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/admin/utils/admin_upload_util.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_map_picker_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/creator_enigma_preview_sheet.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Editor mobile-first dedicado para criar/editar um Enigma com captura rápida
/// de GPS, geração de QR Code, upload de mídia, ferramentas táticas e dicas.
class CreatorEnigmaEditorScreen extends ConsumerStatefulWidget {
  final String eventId;
  final String eventType;
  final String? phaseId;
  final ParseObject? enigma;
  final int suggestedOrder;
  final Map<String, dynamic>? initialAiDraft;

  const CreatorEnigmaEditorScreen({
    super.key,
    required this.eventId,
    required this.eventType,
    this.phaseId,
    this.enigma,
    this.suggestedOrder = 1,
    this.initialAiDraft,
  });

  @override
  ConsumerState<CreatorEnigmaEditorScreen> createState() =>
      _CreatorEnigmaEditorScreenState();
}

class _CreatorEnigmaEditorScreenState
    extends ConsumerState<CreatorEnigmaEditorScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _instructionCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _acceptedAnswersCtrl;
  late final TextEditingController _orderCtrl;
  late final TextEditingController _prizeCtrl;
  late final TextEditingController _imageUrlCtrl;
  late final TextEditingController _audioUrlCtrl;
  late final TextEditingController _compassCoordsCtrl;
  late final TextEditingController _compassPriceCtrl;
  late final TextEditingController _compassDurationCtrl;
  late final TextEditingController _mapPriceCtrl;
  late final TextEditingController _radarPriceCtrl;

  late String _selectedType;
  late String _selectedDifficulty;
  late bool _hasCompass;
  late bool _hasMap;
  late bool _hasRadar;
  late bool _enableToolTimer;
  late bool _enableFakeTargets;
  late List<String> _selectedCharacteristics;
  late List<String> _linkedHints;
  final List<Map<String, dynamic>> _pendingAiHints = [];

  List<ParseObject> _availableHints = [];
  bool _loadingHints = true;
  bool _isLocating = false;
  bool _isSaving = false;
  bool _isCopilotRunning = false;

  bool get _isEdit => widget.enigma != null;
  bool get _isClassic => widget.eventType == 'classic';

  static const _characteristicOptions = [
    {'key': 'exploracao', 'label': 'Exploração', 'icon': FontAwesomeIcons.compass},
    {'key': 'corrida', 'label': 'Corrida', 'icon': FontAwesomeIcons.personRunning},
    {'key': 'camera', 'label': 'Câmera', 'icon': FontAwesomeIcons.camera},
    {'key': 'noite', 'label': 'Noite', 'icon': FontAwesomeIcons.moon},
    {'key': 'dia', 'label': 'Dia', 'icon': FontAwesomeIcons.sun},
    {'key': 'nado', 'label': 'Nado', 'icon': FontAwesomeIcons.personSwimming},
    {'key': 'escalada', 'label': 'Escalada', 'icon': FontAwesomeIcons.mountain},
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.enigma;
    final draft = widget.initialAiDraft;

    _titleCtrl = TextEditingController(
      text: e?.get<String>('title') ?? (draft?['title']?.toString() ?? ''),
    );
    _instructionCtrl = TextEditingController(
      text: e?.get<String>('instruction') ??
          (draft?['instruction']?.toString() ?? ''),
    );
    _codeCtrl = TextEditingController(
      text: e?.get<String>('code') ?? (draft?['code']?.toString() ?? ''),
    );
    final rawAccepted = e?.get<List<dynamic>>('acceptedAnswers') ??
        (draft?['acceptedAnswers'] as List<dynamic>?) ??
        [];
    _acceptedAnswersCtrl = TextEditingController(
      text: rawAccepted.map((x) => x.toString()).join(', '),
    );
    _orderCtrl = TextEditingController(
      text: (e?.get<num>('order')?.toInt() ?? widget.suggestedOrder).toString(),
    );
    _prizeCtrl = TextEditingController(
      text: e?.get<dynamic>('prize')?.toString() ??
          (draft?['prize']?.toString() ?? '0'),
    );
    _imageUrlCtrl = TextEditingController(
      text: e?.get<String>('imageUrl') ?? e?.get<String>('photoUrl') ?? '',
    );
    _audioUrlCtrl = TextEditingController(
      text: e?.get<String>('audioUrl') ?? '',
    );
    _compassCoordsCtrl = TextEditingController(
      text: e?.get<String>('compassCoords') ?? '',
    );
    _compassPriceCtrl = TextEditingController(
      text: ((e?.get<num>('arPrice') ?? e?.get<num>('compassPrice'))?.toDouble() ?? 15.0).toStringAsFixed(2),
    );
    _compassDurationCtrl = TextEditingController(
      text: (e?.get<num>('compassDuration')?.toInt() ?? 0).toString(),
    );
    _mapPriceCtrl = TextEditingController(
      text: (e?.get<num>('mapPrice')?.toDouble() ?? 4.99).toStringAsFixed(2),
    );
    _radarPriceCtrl = TextEditingController(
      text: (e?.get<num>('radarPrice')?.toDouble() ?? 2.99).toStringAsFixed(2),
    );

    final rawType = (e?.get<String>('type') ??
            draft?['type']?.toString() ??
            'text')
        .toLowerCase();
    _selectedType = ['text', 'gps', 'qrcode', 'photo', 'audio'].contains(rawType)
        ? rawType
        : 'text';
    _selectedDifficulty =
        (e?.get<String>('difficulty') ??
                draft?['difficulty']?.toString() ??
                'MÉDIA')
            .toUpperCase();
    _hasCompass = e?.get<bool>('hasAr') == true ||
        e?.get<bool>('hasCompass') == true ||
        draft?['hasAr'] == true;
    _hasMap = e?.get<bool>('hasMap') == true || draft?['hasMap'] == true;
    _hasRadar =
        e?.get<bool>('hasRadar') == true || draft?['hasRadar'] == true;
    _enableToolTimer = e?.get<bool>('enableToolTimer') ?? true;
    _enableFakeTargets = e?.get<bool>('enableFakeTargets') ?? true;

    _selectedCharacteristics = List<String>.from(
      (e?.get<List<dynamic>>('characteristics') ??
              (draft?['characteristics'] as List<dynamic>? ?? []))
          .map((x) => x.toString()),
    );
    _linkedHints = List<String>.from(
      e?.get<List<dynamic>>('linkedHints')?.map((x) => x.toString()) ?? [],
    );

    final rawAiHints = draft?['hints'] as List<dynamic>? ?? [];
    for (final item in rawAiHints) {
      if (item is Map) {
        final desc = (item['description'] ?? '').toString().trim();
        if (desc.isNotEmpty) {
          _pendingAiHints.add({
            'description': desc,
            'price': (item['price'] as num?)?.toDouble() ?? 0.0,
            'selected': true,
          });
        }
      }
    }

    _loadHints();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _instructionCtrl.dispose();
    _codeCtrl.dispose();
    _acceptedAnswersCtrl.dispose();
    _orderCtrl.dispose();
    _prizeCtrl.dispose();
    _imageUrlCtrl.dispose();
    _audioUrlCtrl.dispose();
    _compassCoordsCtrl.dispose();
    _compassPriceCtrl.dispose();
    _compassDurationCtrl.dispose();
    _mapPriceCtrl.dispose();
    _radarPriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHints() async {
    try {
      final hints = await ref.read(creatorRepositoryProvider).fetchHints();
      if (mounted) {
        setState(() {
          _availableHints = hints;
          _loadingHints = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingHints = false);
    }
  }

  String _generateQrCodeToken() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    final suffix = String.fromCharCodes(
      Iterable.generate(8, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );
    return 'ENIGMA-$suffix';
  }

  Future<void> _captureCurrentGps(TextEditingController targetCtrl) async {
    setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          showStudioSnackBar(
            context,
            'Ative o GPS do celular para capturar as coordenadas.',
            isError: true,
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showStudioSnackBar(
            context,
            'Permissão de localização negada.',
            isError: true,
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          targetCtrl.text =
              '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';
        });
        showStudioSnackBar(context, 'Coordenadas capturadas do GPS!');
      }
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao ler GPS: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _createQuickHint() async {
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '2.00');

    final created = await showDialog<bool>(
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
              icon: FontAwesomeIcons.lightbulb,
              color: AppColors.amareloVale,
            ),
            const SizedBox(width: 10),
            Text(
              'NOVA DICA',
              style: GoogleFonts.cinzel(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StudioTextField(
              controller: descCtrl,
              label: 'Texto da Dica',
              hint: 'Ex: Olhe para cima perto da fonte...',
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            StudioTextField(
              controller: priceCtrl,
              label: 'Preço (R\$)',
              hint: '0.00 = Grátis',
              useOrbitron: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'CANCELAR',
              style: GoogleFonts.cinzel(color: EnigmaStudioTokens.mutedText),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              if (descCtrl.text.trim().isEmpty) return;
              final price = double.tryParse(
                    priceCtrl.text.replaceAll(',', '.').trim(),
                  ) ??
                  0.0;
              final newHintId = await ref.read(creatorRepositoryProvider).saveHint(
                data: {
                  'description': descCtrl.text.trim(),
                  'title': descCtrl.text.trim().split('\n').first,
                  'price': price,
                  'type': 'text',
                  if (widget.enigma?.objectId != null)
                    'linkedEnigmaId': widget.enigma!.objectId,
                },
              );
              if (newHintId.isNotEmpty) {
                _linkedHints.add(newHintId);
              }
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('SALVAR DICA'),
          ),
        ],
      ),
    );

    if (created == true) {
      await _loadHints();
    }
  }

  double _parseDouble(String text, double fallback) {
    return double.tryParse(text.replaceAll(',', '.').trim()) ?? fallback;
  }

  Future<void> _saveEnigma() async {
    if (!_formKey.currentState!.validate()) return;

    if ((_hasCompass || _hasMap || _hasRadar) &&
        _compassCoordsCtrl.text.trim().isEmpty &&
        _selectedType != 'gps') {
      showStudioSnackBar(
        context,
        'Informe as coordenadas alvo para as ferramentas táticas.',
        isError: true,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      var code = _codeCtrl.text.trim();
      if (code.isEmpty) {
        code = _generateQrCodeToken();
      }

      final coordsValue = _compassCoordsCtrl.text.trim().isNotEmpty
          ? _compassCoordsCtrl.text.trim()
          : (_selectedType == 'gps' ? code : '');

      final repo = ref.read(creatorRepositoryProvider);

      for (final aiHint in _pendingAiHints) {
        if (aiHint['selected'] != true) continue;
        final desc = (aiHint['description'] ?? '').toString().trim();
        if (desc.isEmpty) continue;
        final newHintId = await repo.saveHint(
          data: {
            'description': desc,
            'title': desc.split('\n').first,
            'price': (aiHint['price'] as num?)?.toDouble() ?? 0.0,
            'type': 'text',
            if (widget.enigma?.objectId != null)
              'linkedEnigmaId': widget.enigma!.objectId,
          },
        );
        if (newHintId.isNotEmpty && !_linkedHints.contains(newHintId)) {
          _linkedHints.add(newHintId);
        }
      }

      final data = <String, dynamic>{
        'order': int.tryParse(_orderCtrl.text.trim()) ?? 1,
        'title': _titleCtrl.text.trim(),
        'instruction': _instructionCtrl.text.trim(),
        'code': code,
        'acceptedAnswers': _acceptedAnswersCtrl.text
            .split(RegExp(r'[,;\n]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        'type': _selectedType,
        'difficulty': _selectedDifficulty,
        'prize': _isClassic ? '0' : (_prizeCtrl.text.trim().isEmpty ? '0' : _prizeCtrl.text.trim()),
        'imageUrl': _imageUrlCtrl.text.trim(),
        'audioUrl': _audioUrlCtrl.text.trim(),
        'hasAr': _hasCompass,
        'hasCompass': false,
        'hasMap': _hasMap,
        'hasRadar': _hasRadar,
        'arCoords': coordsValue,
        'compassCoords': coordsValue,
        'mapCoords': coordsValue,
        'radarCoords': coordsValue,
        'arPrice': _parseDouble(_compassPriceCtrl.text, 15.0),
        'compassPrice': _parseDouble(_compassPriceCtrl.text, 15.0),
        'compassDuration': int.tryParse(_compassDurationCtrl.text.trim()) ?? 0,
        'mapPrice': _parseDouble(_mapPriceCtrl.text, 4.99),
        'radarPrice': _parseDouble(_radarPriceCtrl.text, 2.99),
        'enableToolTimer': _enableToolTimer,
        'enableFakeTargets': _enableFakeTargets,
        'characteristics': _selectedCharacteristics,
        'linkedHints': _linkedHints,
        if (!_isEdit) 'status': 'open',
      };

      await repo.saveEnigma(
        eventId: widget.eventId,
        phaseId: widget.phaseId,
        enigmaId: widget.enigma?.objectId,
        data: data,
      );

      if (!mounted) return;
      showStudioSnackBar(
        context,
        _isEdit ? 'Enigma atualizado!' : 'Enigma criado com sucesso!',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showStudioSnackBar(context, 'Erro ao salvar enigma: $e', isError: true);
    }
  }

  Future<void> _openCopilotAssistant() async {
    final promptCtrl = TextEditingController();
    final hasExisting = _instructionCtrl.text.trim().isNotEmpty;
    String mode = hasExisting ? 'improve_enigma' : 'new_enigma';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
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
                  'COPILOTO IA',
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: 15,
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
              if (hasExisting) ...[
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Aprimorar Atual'),
                      selected: mode == 'improve_enigma',
                      selectedColor: AppColors.amareloVale,
                      onSelected: (_) =>
                          setModalState(() => mode = 'improve_enigma'),
                    ),
                    ChoiceChip(
                      label: const Text('Gerar Novo'),
                      selected: mode == 'new_enigma',
                      selectedColor: AppColors.verdeVale,
                      onSelected: (_) =>
                          setModalState(() => mode = 'new_enigma'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              StudioTextField(
                controller: promptCtrl,
                label: mode == 'improve_enigma'
                    ? 'Como melhorar? (Opcional)'
                    : 'Ideia para o Enigma *',
                hint: mode == 'improve_enigma'
                    ? 'Ex: Deixar mais misterioso e gerar respostas aceitas'
                    : 'Ex: Charada de lógica sobre o relógio antigo da praça',
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'CANCELAR',
                style: GoogleFonts.cinzel(color: EnigmaStudioTokens.mutedText),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const FaIcon(FontAwesomeIcons.wandMagicSparkles, size: 12),
              label: const Text('GERAR'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    if (mode == 'new_enigma' && promptCtrl.text.trim().length < 3) {
      showStudioSnackBar(
        context,
        'Descreva brevemente o enigma desejado.',
        isError: true,
      );
      return;
    }

    setState(() => _isCopilotRunning = true);
    try {
      final res = await ref.read(creatorRepositoryProvider).generateEnigmaCopilot(
            mode: mode,
            eventName: 'Expedição O Enigma',
            eventLocation: 'Brasil',
            eventType: widget.eventType,
            prompt: promptCtrl.text.trim(),
            existingTitle: _titleCtrl.text.trim(),
            existingInstruction: _instructionCtrl.text.trim(),
            existingCode: _codeCtrl.text.trim(),
            difficulty: _selectedDifficulty,
            preferredType: _selectedType,
          );

      if (!mounted) return;
      setState(() {
        _titleCtrl.text = (res['title'] ?? _titleCtrl.text).toString();
        _instructionCtrl.text =
            (res['instruction'] ?? _instructionCtrl.text).toString();
        _codeCtrl.text = (res['code'] ?? _codeCtrl.text).toString();
        final rawAcc = res['acceptedAnswers'] as List<dynamic>? ?? [];
        if (rawAcc.isNotEmpty) {
          _acceptedAnswersCtrl.text = rawAcc.map((e) => e.toString()).join(', ');
        }
        final t = (res['type'] ?? _selectedType).toString();
        if (['text', 'gps', 'qrcode'].contains(t)) {
          _selectedType = t;
        }
        final d = (res['difficulty'] ?? _selectedDifficulty).toString().toUpperCase();
        if (['FÁCIL', 'MÉDIA', 'DIFÍCIL'].contains(d)) {
          _selectedDifficulty = d;
        }
        final chars = (res['characteristics'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList();
        if (chars.isNotEmpty) {
          _selectedCharacteristics = chars;
        }
        final hints = res['hints'] as List<dynamic>? ?? [];
        for (final item in hints) {
          if (item is Map &&
              (item['description'] ?? '').toString().trim().isNotEmpty) {
            _pendingAiHints.add({
              'description': item['description'].toString().trim(),
              'price': (item['price'] as num?)?.toDouble() ?? 0.0,
              'selected': true,
            });
          }
        }
        _isCopilotRunning = false;
      });
      showStudioSnackBar(context, 'Sugestão aplicada pelo Copiloto IA!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCopilotRunning = false);
      showStudioSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _generateHintsWithAi() async {
    if (_instructionCtrl.text.trim().isEmpty && _titleCtrl.text.trim().isEmpty) {
      showStudioSnackBar(
        context,
        'Preencha o título ou instrução antes de gerar dicas.',
        isError: true,
      );
      return;
    }

    setState(() => _isCopilotRunning = true);
    try {
      final res = await ref.read(creatorRepositoryProvider).generateEnigmaCopilot(
            mode: 'hints_only',
            eventName: 'Expedição O Enigma',
            eventLocation: 'Brasil',
            eventType: widget.eventType,
            existingTitle: _titleCtrl.text.trim(),
            existingInstruction: _instructionCtrl.text.trim(),
            existingCode: _codeCtrl.text.trim(),
            difficulty: _selectedDifficulty,
            preferredType: _selectedType,
          );
      if (!mounted) return;
      final hints = res['hints'] as List<dynamic>? ?? [];
      setState(() {
        for (final item in hints) {
          if (item is Map &&
              (item['description'] ?? '').toString().trim().isNotEmpty) {
            _pendingAiHints.add({
              'description': item['description'].toString().trim(),
              'price': (item['price'] as num?)?.toDouble() ?? 0.0,
              'selected': true,
            });
          }
        }
        _isCopilotRunning = false;
      });
      showStudioSnackBar(
        context,
        '${hints.length} dicas sugeridas pela IA prontas abaixo!',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCopilotRunning = false);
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
            title: _isEdit ? 'EDITAR ENIGMA' : 'FORJAR ENIGMA',
            badgeLabel: _isClassic ? 'EXPEDIÇÃO CLÁSSICA' : 'ACHE & GANHE',
            badgeIcon:
                _isClassic ? FontAwesomeIcons.compass : FontAwesomeIcons.gem,
            badgeColor:
                _isClassic ? AppColors.verdeVale : AppColors.amareloVale,
            trailing: _selectedType == 'qrcode' && _codeCtrl.text.trim().isNotEmpty
                ? StudioCircleIconButton(
                    icon: FontAwesomeIcons.qrcode,
                    iconColor: AppColors.amareloVale,
                    onTap: () => CreatorEnigmaPreviewSheet.showQrCodeDialog(
                      context,
                      code: _codeCtrl.text.trim(),
                      title: _titleCtrl.text.trim(),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildIdentityCard(),
                    const SizedBox(height: 14),
                    _buildValidationCard(),
                    const SizedBox(height: 14),
                    _buildMediaCard(),
                    const SizedBox(height: 14),
                    _buildTacticalToolsCard(),
                    const SizedBox(height: 14),
                    _buildCharacteristicsCard(),
                    const SizedBox(height: 14),
                    _buildHintsCard(),
                    const SizedBox(height: 22),
                    StudioPrimaryButton(
                      label: _isEdit ? 'SALVAR ENIGMA' : 'PUBLICAR ENIGMA',
                      icon: FontAwesomeIcons.check,
                      backgroundColor: AppColors.amareloVale,
                      foregroundColor: Colors.black,
                      isLoading: _isSaving,
                      onPressed: _saveEnigma,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentityCard() {
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: StudioSectionTitle(
                  title: 'Códice & Conteúdo',
                  icon: FontAwesomeIcons.scroll,
                ),
              ),
              TextButton.icon(
                onPressed: _isCopilotRunning ? null : _openCopilotAssistant,
                icon: _isCopilotRunning
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.amareloVale,
                        ),
                      )
                    : const FaIcon(
                        FontAwesomeIcons.wandMagicSparkles,
                        size: 11,
                        color: AppColors.amareloVale,
                      ),
                label: Text(
                  'COPILOTO IA',
                  style: GoogleFonts.cinzel(
                    color: AppColors.amareloVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _typeChip('text', 'CHARADA', FontAwesomeIcons.font),
              _typeChip('gps', 'GPS', FontAwesomeIcons.locationDot),
              _typeChip('qrcode', 'QR CODE', FontAwesomeIcons.qrcode),
              _typeChip('photo', 'FOTO', FontAwesomeIcons.camera),
              _typeChip('audio', 'ÁUDIO', FontAwesomeIcons.headphones),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 90,
                child: StudioTextField(
                  controller: _orderCtrl,
                  label: 'Ordem',
                  icon: FontAwesomeIcons.hashtag,
                  useOrbitron: true,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StudioTextField(
                  controller: _titleCtrl,
                  label: 'Título do Enigma',
                  hint: 'Ex: A Câmara Secreta',
                  icon: FontAwesomeIcons.heading,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _instructionCtrl,
            label: 'Manuscrito / Instrução (Markdown) *',
            hint: 'Escreva a charada ou orientação para o caçador...',
            icon: FontAwesomeIcons.featherPointed,
            maxLines: 4,
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'A instrução do enigma é obrigatória.'
                : null,
          ),
          if (!_isClassic) ...[
            const SizedBox(height: 14),
            StudioTextField(
              controller: _prizeCtrl,
              label: 'Prêmio deste Baú (R\$)',
              hint: 'Ex: 50.00',
              icon: FontAwesomeIcons.coins,
              iconColor: AppColors.amareloVale,
              useOrbitron: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: ['FÁCIL', 'MÉDIA', 'DIFÍCIL'].map((d) {
              final selected = _selectedDifficulty.toUpperCase() == d;
              return ChoiceChip(
                label: Text(
                  d,
                  style: GoogleFonts.cinzel(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.black : Colors.white70,
                  ),
                ),
                selected: selected,
                selectedColor: AppColors.amareloVale,
                backgroundColor: EnigmaStudioTokens.surfaceDeep,
                side: BorderSide(
                  color: selected
                      ? AppColors.amareloVale
                      : EnigmaStudioTokens.border,
                ),
                onSelected: (_) => setState(() => _selectedDifficulty = d),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _typeChip(String value, String label, FaIconData icon) {
    final selected = _selectedType == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedType = value;
          if (value == 'qrcode' && _codeCtrl.text.trim().isEmpty) {
            _codeCtrl.text = _generateQrCodeToken();
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.verdeVale.withValues(alpha: 0.2)
              : EnigmaStudioTokens.surfaceDeep,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.verdeVale : EnigmaStudioTokens.border,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(
              icon,
              size: 12,
              color: selected ? AppColors.verdeVale : EnigmaStudioTokens.mutedText,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.cinzel(
                color: selected ? Colors.white : EnigmaStudioTokens.mutedText,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValidationCard() {
    final isGps = _selectedType == 'gps';
    final isQr = _selectedType == 'qrcode';

    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionTitle(
            title: 'Chave de Validação',
            icon: FontAwesomeIcons.key,
          ),
          const SizedBox(height: 12),
          StudioTextField(
            controller: _codeCtrl,
            label: isGps
                ? 'Coordenadas Alvo (Lat, Lng)'
                : (isQr ? 'Código do QR Code' : 'Resposta / Senha Secreta'),
            hint: isGps
                ? '-6.530123, -49.851234'
                : (isQr ? 'ENIGMA-XXXX' : 'Palavra-chave exata'),
            icon: isGps
                ? FontAwesomeIcons.locationCrosshairs
                : (isQr ? FontAwesomeIcons.qrcode : FontAwesomeIcons.lock),
            iconColor: AppColors.amareloVale,
            useOrbitron: isGps || isQr,
          ),
          if (isGps) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: StudioPrimaryButton(
                    label: 'MEU GPS',
                    icon: FontAwesomeIcons.locationCrosshairs,
                    isLoading: _isLocating,
                    onPressed: () => _captureCurrentGps(_codeCtrl),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await CreatorMapPickerScreen.pickCoordinates(
                        context,
                        rawCoords: _codeCtrl.text,
                      );
                      if (picked != null && mounted) {
                        setState(() {
                          _codeCtrl.text = picked;
                          if (_compassCoordsCtrl.text.trim().isEmpty) {
                            _compassCoordsCtrl.text = picked;
                          }
                        });
                      }
                    },
                    icon: const FaIcon(
                      FontAwesomeIcons.mapLocationDot,
                      size: 13,
                      color: AppColors.amareloVale,
                    ),
                    label: Text(
                      'PIN NO MAPA',
                      style: GoogleFonts.cinzel(
                        color: AppColors.amareloVale,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: AppColors.amareloVale.withValues(alpha: 0.6),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (!isGps) ...[
            const SizedBox(height: 12),
            StudioTextField(
              controller: _acceptedAnswersCtrl,
              label: 'Variações Aceitas (Opcional)',
              hint: 'Ex: Canaa, Canaa dos Carajas, Carajas (separe por vírgula)',
              icon: FontAwesomeIcons.listCheck,
            ),
          ],
          if (isQr) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _codeCtrl.text = _generateQrCodeToken());
                    },
                    icon: const FaIcon(
                      FontAwesomeIcons.arrowsRotate,
                      size: 12,
                      color: AppColors.verdeVale,
                    ),
                    label: Text(
                      'GERAR TOKEN',
                      style: GoogleFonts.cinzel(
                        color: AppColors.verdeVale,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: AppColors.verdeVale.withValues(alpha: 0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final code = _codeCtrl.text.trim();
                      if (code.isEmpty) return;
                      CreatorEnigmaPreviewSheet.showQrCodeDialog(
                        context,
                        code: code,
                        title: _titleCtrl.text.trim(),
                      );
                    },
                    icon: const FaIcon(
                      FontAwesomeIcons.qrcode,
                      size: 12,
                      color: AppColors.amareloVale,
                    ),
                    label: Text(
                      'VER QR CODE',
                      style: GoogleFonts.cinzel(
                        color: AppColors.amareloVale,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: AppColors.amareloVale.withValues(alpha: 0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMediaCard() {
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionTitle(
            title: 'Mídia do Códice',
            icon: FontAwesomeIcons.photoFilm,
          ),
          const SizedBox(height: 12),
          StudioTextField(
            controller: _imageUrlCtrl,
            label: 'Imagem (Opcional)',
            hint: 'https://...',
            icon: FontAwesomeIcons.image,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final url = await AdminUploadUtil.takeAndUploadPhoto(context);
                    if (url != null && mounted) {
                      setState(() => _imageUrlCtrl.text = url);
                    }
                  },
                  icon: const FaIcon(
                    FontAwesomeIcons.camera,
                    size: 12,
                    color: AppColors.verdeVale,
                  ),
                  label: Text(
                    'CÂMERA',
                    style: GoogleFonts.cinzel(
                      color: AppColors.verdeVale,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: EnigmaStudioTokens.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final url = await AdminUploadUtil.pickAndUploadImage(context);
                    if (url != null && mounted) {
                      setState(() => _imageUrlCtrl.text = url);
                    }
                  },
                  icon: const FaIcon(
                    FontAwesomeIcons.images,
                    size: 12,
                    color: AppColors.amareloVale,
                  ),
                  label: Text(
                    'GALERIA',
                    style: GoogleFonts.cinzel(
                      color: AppColors.amareloVale,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: EnigmaStudioTokens.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          StudioTextField(
            controller: _audioUrlCtrl,
            label: 'Áudio Narrado (Opcional)',
            hint: 'https://...',
            icon: FontAwesomeIcons.headphones,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final url = await AdminUploadUtil.pickAndUploadAudio(context);
              if (url != null && mounted) {
                setState(() => _audioUrlCtrl.text = url);
              }
            },
            icon: const FaIcon(
              FontAwesomeIcons.fileAudio,
              size: 12,
              color: AppColors.verdeVale,
            ),
            label: Text(
              'ENVIAR ARQUIVO DE ÁUDIO',
              style: GoogleFonts.cinzel(
                color: AppColors.verdeVale,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: EnigmaStudioTokens.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTacticalToolsCard() {
    final anyTool = _hasCompass || _hasMap || _hasRadar;

    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionTitle(
            title: 'Arsenal Tático do Enigma',
            icon: FontAwesomeIcons.eye,
          ),
          const SizedBox(height: 8),
          _toolSwitch(
            title: 'Visão AR (Realidade Aumentada)',
            icon: FontAwesomeIcons.eye,
            value: _hasCompass,
            onChanged: (v) => setState(() => _hasCompass = v),
          ),
          _toolSwitch(
            title: 'Mapa de Raio',
            icon: FontAwesomeIcons.mapLocationDot,
            value: _hasMap,
            onChanged: (v) => setState(() => _hasMap = v),
          ),
          _toolSwitch(
            title: 'Radar de Proximidade',
            icon: FontAwesomeIcons.satelliteDish,
            value: _hasRadar,
            onChanged: (v) => setState(() => _hasRadar = v),
          ),
          if (anyTool) ...[
            const Divider(color: EnigmaStudioTokens.border, height: 22),
            StudioTextField(
              controller: _compassCoordsCtrl,
              label: 'Coordenadas do Alvo Tático',
              hint: '-6.530123, -49.851234',
              icon: FontAwesomeIcons.locationDot,
              iconColor: AppColors.amareloVale,
              useOrbitron: true,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLocating
                        ? null
                        : () => _captureCurrentGps(_compassCoordsCtrl),
                    icon: const FaIcon(
                      FontAwesomeIcons.locationCrosshairs,
                      size: 13,
                      color: AppColors.verdeVale,
                    ),
                    label: Text(
                      'GPS ATUAL',
                      style: GoogleFonts.cinzel(
                        color: AppColors.verdeVale,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: AppColors.verdeVale.withValues(alpha: 0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await CreatorMapPickerScreen.pickCoordinates(
                        context,
                        rawCoords: _compassCoordsCtrl.text,
                      );
                      if (picked != null && mounted) {
                        setState(() => _compassCoordsCtrl.text = picked);
                      }
                    },
                    icon: const FaIcon(
                      FontAwesomeIcons.mapLocationDot,
                      size: 13,
                      color: AppColors.amareloVale,
                    ),
                    label: Text(
                      'MAPA',
                      style: GoogleFonts.cinzel(
                        color: AppColors.amareloVale,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: AppColors.amareloVale.withValues(alpha: 0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (_hasCompass)
                  Expanded(
                    child: StudioTextField(
                      controller: _compassPriceCtrl,
                      label: 'Visão AR (R\$)',
                      useOrbitron: true,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                if (_hasCompass && (_hasMap || _hasRadar))
                  const SizedBox(width: 10),
                if (_hasMap)
                  Expanded(
                    child: StudioTextField(
                      controller: _mapPriceCtrl,
                      label: 'Mapa (R\$)',
                      useOrbitron: true,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                if (_hasMap && _hasRadar) const SizedBox(width: 10),
                if (_hasRadar)
                  Expanded(
                    child: StudioTextField(
                      controller: _radarPriceCtrl,
                      label: 'Radar (R\$)',
                      useOrbitron: true,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Cronômetro Ativo (15 min)',
                style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
              ),
              activeThumbColor: AppColors.amareloVale,
              value: _enableToolTimer,
              onChanged: (v) => setState(() => _enableToolTimer = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Alvos Falsos (Decoys)',
                style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
              ),
              activeThumbColor: AppColors.amareloVale,
              value: _enableFakeTargets,
              onChanged: (v) => setState(() => _enableFakeTargets = v),
            ),
          ],
        ],
      ),
    );
  }

  Widget _toolSwitch({
    required String title,
    required FaIconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: StudioIconBadge(
        icon: icon,
        color: value ? AppColors.amareloVale : EnigmaStudioTokens.mutedText,
        size: 32,
        iconSize: 13,
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      activeThumbColor: AppColors.amareloVale,
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _buildCharacteristicsCard() {
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudioSectionTitle(
            title: 'Características da Missão',
            icon: FontAwesomeIcons.tags,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _characteristicOptions.map((item) {
              final key = item['key'] as String;
              final selected = _selectedCharacteristics.contains(key);
              return FilterChip(
                avatar: FaIcon(
                  item['icon'] as FaIconData,
                  size: 12,
                  color: selected ? Colors.black : AppColors.verdeVale,
                ),
                label: Text(
                  (item['label'] as String).toUpperCase(),
                  style: GoogleFonts.cinzel(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.black : Colors.white,
                  ),
                ),
                selected: selected,
                selectedColor: AppColors.amareloVale,
                checkmarkColor: Colors.black,
                backgroundColor: EnigmaStudioTokens.surfaceDeep,
                side: BorderSide(
                  color: selected
                      ? AppColors.amareloVale
                      : EnigmaStudioTokens.border,
                ),
                onSelected: (isSel) {
                  setState(() {
                    if (isSel) {
                      _selectedCharacteristics.add(key);
                    } else {
                      _selectedCharacteristics.remove(key);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildHintsCard() {
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: StudioSectionTitle(
                  title: 'Pistas Vinculadas',
                  icon: FontAwesomeIcons.lightbulb,
                ),
              ),
              TextButton.icon(
                onPressed: _isCopilotRunning ? null : _generateHintsWithAi,
                icon: const FaIcon(
                  FontAwesomeIcons.wandMagicSparkles,
                  size: 11,
                  color: AppColors.verdeVale,
                ),
                label: Text(
                  'DICAS IA',
                  style: GoogleFonts.cinzel(
                    color: AppColors.verdeVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _createQuickHint,
                icon: const FaIcon(
                  FontAwesomeIcons.plus,
                  size: 11,
                  color: AppColors.amareloVale,
                ),
                label: Text(
                  'CRIAR',
                  style: GoogleFonts.cinzel(
                    color: AppColors.amareloVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (_pendingAiHints.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'SUGESTÕES DA IA (SERÃO SALVAS COM O ENIGMA)',
              style: GoogleFonts.cinzel(
                color: AppColors.amareloVale,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            ..._pendingAiHints.asMap().entries.map((entry) {
              final item = entry.value;
              final price = (item['price'] as num?)?.toDouble() ?? 0.0;
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: item['selected'] == true,
                activeColor: AppColors.amareloVale,
                checkColor: Colors.black,
                title: Text(
                  (item['description'] ?? '').toString(),
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
                ),
                subtitle: Text(
                  price > 0
                      ? 'R\$ ${price.toStringAsFixed(2)} • Sugestão IA'
                      : 'Pista gratuita • Sugestão IA',
                  style: GoogleFonts.orbitron(
                    color: AppColors.amareloVale,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onChanged: (checked) {
                  setState(() {
                    item['selected'] = checked == true;
                  });
                },
              );
            }),
            const Divider(color: EnigmaStudioTokens.border, height: 16),
          ],
          if (_loadingHints)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.amareloVale),
              ),
            )
          else if (_availableHints.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Nenhuma dica no banco ainda. Toque em "Criar Dica" acima.',
                style: GoogleFonts.inter(
                  color: EnigmaStudioTokens.mutedText,
                  fontSize: 12,
                ),
              ),
            )
          else
            ..._availableHints.map((hint) {
              final id = hint.objectId!;
              final isSelected = _linkedHints.contains(id);
              final text = hint.get<String>('description') ??
                  hint.get<String>('title') ??
                  'Dica';
              final price = hint.get<num>('price')?.toDouble() ?? 0.0;
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: isSelected,
                activeColor: AppColors.verdeVale,
                title: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
                ),
                subtitle: Text(
                  price > 0
                      ? 'R\$ ${price.toStringAsFixed(2)}'
                      : 'Pista gratuita',
                  style: GoogleFonts.orbitron(
                    color: AppColors.amareloVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onChanged: (checked) {
                  setState(() {
                    if (checked == true) {
                      _linkedHints.add(id);
                    } else {
                      _linkedHints.remove(id);
                    }
                  });
                },
              );
            }),
        ],
      ),
    );
  }
}
