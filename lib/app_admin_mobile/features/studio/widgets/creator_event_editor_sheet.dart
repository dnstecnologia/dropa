import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/admin/utils/admin_upload_util.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/utils/identity_validators.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Bottom sheet mobile-first para criar ou editar um Evento no Studio Creator.
class CreatorEventEditorSheet extends ConsumerStatefulWidget {
  final ParseObject? event;

  const CreatorEventEditorSheet({super.key, this.event});

  static Future<bool> show(BuildContext context, {ParseObject? event}) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreatorEventEditorSheet(event: event),
    );
    return res == true;
  }

  @override
  ConsumerState<CreatorEventEditorSheet> createState() =>
      _CreatorEventEditorSheetState();
}

class _CreatorEventEditorSheetState
    extends ConsumerState<CreatorEventEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _creatorIgCtrl;
  late final TextEditingController _prizeCtrl;
  late final TextEditingController _ticketPriceCtrl;
  late final TextEditingController _prizeImageUrlCtrl;

  late String _eventType;
  late String _prizeType;
  late String _difficulty;
  late String _status;
  bool _isSaving = false;

  bool get _isEdit => widget.event != null;

  @override
  void initState() {
    super.initState();
    final ev = widget.event;
    _titleCtrl = TextEditingController(
      text: ev?.get<String>('title') ?? ev?.get<String>('name') ?? '',
    );
    _descCtrl = TextEditingController(
      text: ev?.get<String>('description') ?? '',
    );
    _locationCtrl = TextEditingController(
      text: ev?.get<String>('location') ?? '',
    );
    _creatorIgCtrl = TextEditingController(
      text: ev?.get<String>('creatorInstagram') ??
          ev?.get<String>('instagram') ??
          '',
    );

    final rawPrize = ev?.get<dynamic>('prize')?.toString() ??
        ev?.get<dynamic>('prizePool')?.toString() ??
        '';
    _prizeCtrl = TextEditingController(text: rawPrize);

    final rawTicket = ev?.get<num>('price')?.toDouble() ?? 0.0;
    _ticketPriceCtrl = TextEditingController(
      text: rawTicket > 0 ? rawTicket.toStringAsFixed(2) : '0.00',
    );
    _prizeImageUrlCtrl = TextEditingController(
      text: ev?.get<String>('prizeImageUrl') ?? '',
    );

    _eventType = ev?.get<String>('eventType') ?? 'classic';
    _prizeType = (ev?.get<String>('prizeType') ?? 'dinheiro').toLowerCase();
    _difficulty = ev?.get<String>('difficulty') ?? 'Média';
    _status = ev?.get<String>('status') ?? 'draft';

    if (!_isEdit || _creatorIgCtrl.text.trim().isEmpty) {
      _loadPreferredInstagram();
    }
  }

  Future<void> _loadPreferredInstagram() async {
    final savedIg = await ref
        .read(creatorRepositoryProvider)
        .fetchPreferredCreatorInstagram();
    if (!mounted || savedIg.isEmpty) return;
    if (_creatorIgCtrl.text.trim().isEmpty) {
      setState(() {
        _creatorIgCtrl.text = savedIg;
      });
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _creatorIgCtrl.dispose();
    _prizeCtrl.dispose();
    _ticketPriceCtrl.dispose();
    _prizeImageUrlCtrl.dispose();
    super.dispose();
  }

  String _selectedTemplate = 'blank';

  void _applyTemplate(String templateKey) {
    setState(() {
      _selectedTemplate = templateKey;
      switch (templateKey) {
        case 'parque_gps':
          _eventType = 'classic';
          _prizeType = 'dinheiro';
          _difficulty = 'Média';
          _titleCtrl.text = 'Expedição no Parque';
          _descCtrl.text =
              'Siga a trilha de pistas e valide seu GPS em cada marco histórico do parque para desbloquear o tesouro final.';
          if (_locationCtrl.text.trim().isEmpty) {
            _locationCtrl.text = 'Parque Municipal';
          }
          if (_prizeCtrl.text.trim().isEmpty) {
            _prizeCtrl.text = '250.00';
          }
          _ticketPriceCtrl.text = '9.90';
          break;
        case 'shopping_qr':
          _eventType = 'find_and_win';
          _prizeType = 'dinheiro';
          _difficulty = 'Fácil';
          _titleCtrl.text = 'Caça ao QR no Shopping';
          _descCtrl.text =
              'Encontre as placas QR espalhadas pelos corredores e lojas parceiras. Cada baú encontrado libera premiação instantânea!';
          if (_locationCtrl.text.trim().isEmpty) {
            _locationCtrl.text = 'Shopping Center';
          }
          _prizeCtrl.text = '500.00';
          _ticketPriceCtrl.text = '0.00';
          break;
        case 'live_online':
          _eventType = 'classic';
          _prizeType = 'dinheiro';
          _difficulty = 'Difícil';
          _titleCtrl.text = 'Desafio Relâmpago Ao Vivo';
          _descCtrl.text =
              'Decifre as charadas durante a transmissão ao vivo. O primeiro explorador a resolver todas as fases vence o prêmio!';
          _locationCtrl.text = 'Online • Todo o Brasil';
          _prizeCtrl.text = '300.00';
          _ticketPriceCtrl.text = '5.00';
          break;
        default:
          break;
      }
    });
  }

  double _parseMoney(String text) {
    final cleaned = text
        .replaceAll('R\$', '')
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .trim();
    return double.tryParse(cleaned) ?? 0.0;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(creatorRepositoryProvider);
      final title = _titleCtrl.text.trim();
      final prizeInput = _prizeCtrl.text.trim();
      final creatorInstagram = IdentityValidators.normalizeInstagramHandle(
        _creatorIgCtrl.text,
      );

      String prizePoolVal;
      String prizeVal;
      if (_prizeType == 'objeto') {
        prizePoolVal = '0';
        prizeVal = prizeInput.isNotEmpty ? prizeInput : 'Prêmio Especial';
      } else {
        final numVal = _parseMoney(prizeInput);
        prizePoolVal = numVal.toStringAsFixed(2);
        prizeVal = prizeInput.startsWith('R\$')
            ? prizeInput
            : (numVal > 0 ? 'R\$ ${numVal.toStringAsFixed(2)}' : 'R\$ 0,00');
      }

      final eventId = await repo.saveEvent(
        eventId: widget.event?.objectId,
        data: {
          'title': title,
          'name': title,
          'description': _descCtrl.text.trim(),
          'location': _locationCtrl.text.trim(),
          'creatorInstagram': creatorInstagram,
          'eventType': _eventType,
          'prizeType': _prizeType,
          'prize': prizeVal,
          'prizePool': prizePoolVal,
          'price': _parseMoney(_ticketPriceCtrl.text),
          'difficulty': _difficulty,
          'status': _status,
          if (_prizeImageUrlCtrl.text.trim().isNotEmpty)
            'prizeImageUrl': _prizeImageUrlCtrl.text.trim(),
        },
      );

      // Ao criar um novo evento Clássico, já cria automaticamente a Fase 1
      if (!_isEdit && _eventType == 'classic' && eventId.isNotEmpty) {
        await repo.savePhase(
          eventId: eventId,
          data: {
            'title': 'Fase 1',
            'order': 1,
            'status': 'open',
            'isBlocked': false,
          },
        );
      }

      if (!mounted) return;
      showStudioSnackBar(
        context,
        _isEdit ? 'Evento atualizado!' : 'Evento criado no estúdio!',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showStudioSnackBar(context, 'Erro ao salvar evento: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: EnigmaStudioTokens.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: EnigmaStudioTokens.border, width: 1.4),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Row(
              children: [
                StudioIconBadge(
                  icon: _isEdit
                      ? FontAwesomeIcons.penToSquare
                      : FontAwesomeIcons.compass,
                  color: AppColors.amareloVale,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEdit ? 'EDITAR EXPEDIÇÃO' : 'NOVA EXPEDIÇÃO',
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        'Configure modalidade, local e premiação',
                        style: GoogleFonts.inter(
                          color: EnigmaStudioTokens.mutedText,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                StudioCircleIconButton(
                  icon: FontAwesomeIcons.xmark,
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
          const Divider(color: EnigmaStudioTokens.border, height: 1),
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_isEdit) ...[
                      Text(
                        'MODELOS RÁPIDOS DE EXPEDIÇÃO',
                        style: GoogleFonts.cinzel(
                          color: AppColors.amareloVale,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final tpl in const [
                              ('blank', 'Em Branco', FontAwesomeIcons.file),
                              ('parque_gps', 'Parque GPS', FontAwesomeIcons.tree),
                              ('shopping_qr', 'Shopping QR', FontAwesomeIcons.qrcode),
                              ('live_online', 'Live Ao Vivo', FontAwesomeIcons.towerBroadcast),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  avatar: FaIcon(
                                    tpl.$3,
                                    size: 11,
                                    color: _selectedTemplate == tpl.$1
                                        ? Colors.black
                                        : AppColors.verdeVale,
                                  ),
                                  label: Text(
                                    tpl.$2,
                                    style: GoogleFonts.cinzel(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: _selectedTemplate == tpl.$1
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                  ),
                                  selected: _selectedTemplate == tpl.$1,
                                  selectedColor: AppColors.amareloVale,
                                  backgroundColor:
                                      EnigmaStudioTokens.surfaceDeep,
                                  onSelected: (_) => _applyTemplate(tpl.$1),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    StudioTextField(
                      controller: _titleCtrl,
                      label: 'Nome do Evento *',
                      hint: 'Ex: O Tesouro da Serra',
                      icon: FontAwesomeIcons.scroll,
                      textCapitalization: TextCapitalization.sentences,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Informe o nome do evento.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    StudioTextField(
                      controller: _locationCtrl,
                      label: 'Cidade / Região *',
                      hint: 'Ex: Canaã dos Carajás - PA',
                      icon: FontAwesomeIcons.locationDot,
                      iconColor: AppColors.amareloVale,
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Informe o local do evento.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    StudioTextField(
                      controller: _creatorIgCtrl,
                      label: 'Instagram do Criador *',
                      hint: 'Ex: @seu_instagram (salvo p/ próximos eventos)',
                      icon: FontAwesomeIcons.instagram,
                      iconColor: const Color(0xFFF77737),
                      validator: IdentityValidators.validateInstagramField,
                    ),
                    const SizedBox(height: 14),
                    StudioTextField(
                      controller: _descCtrl,
                      label: 'Narrativa & Regras',
                      hint: 'Descreva a história da expedição para os caçadores...',
                      icon: FontAwesomeIcons.featherPointed,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    _buildChoiceLabel('MODALIDADE DO JOGO'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _SelectableOptionTile(
                            title: 'CLÁSSICO',
                            subtitle: 'Trilha por fases',
                            icon: FontAwesomeIcons.compass,
                            selected: _eventType == 'classic',
                            accentColor: AppColors.verdeVale,
                            onTap: () => setState(() => _eventType = 'classic'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SelectableOptionTile(
                            title: 'ACHE & GANHE',
                            subtitle: 'Baús livres',
                            icon: FontAwesomeIcons.gem,
                            selected: _eventType == 'find_and_win',
                            accentColor: AppColors.amareloVale,
                            onTap: () =>
                                setState(() => _eventType = 'find_and_win'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildChoiceLabel('TIPO DE PREMIAÇÃO'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _SelectableOptionTile(
                            title: 'DINHEIRO',
                            subtitle: 'Prêmio em Pix',
                            icon: FontAwesomeIcons.coins,
                            selected: _prizeType == 'dinheiro',
                            accentColor: AppColors.verdeVale,
                            onTap: () => setState(() => _prizeType = 'dinheiro'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SelectableOptionTile(
                            title: 'OBJETO',
                            subtitle: 'Prêmio físico',
                            icon: FontAwesomeIcons.gift,
                            selected: _prizeType == 'objeto',
                            accentColor: AppColors.amareloVale,
                            onTap: () => setState(() => _prizeType = 'objeto'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: StudioTextField(
                            controller: _prizeCtrl,
                            label: _prizeType == 'objeto'
                                ? 'Nome do Prêmio'
                                : 'Prêmio Total (R\$)',
                            hint: _prizeType == 'objeto' ? 'Ex: iPhone 17' : '500.00',
                            icon: FontAwesomeIcons.trophy,
                            iconColor: AppColors.amareloVale,
                            useOrbitron: _prizeType != 'objeto',
                            keyboardType: _prizeType == 'objeto'
                                ? TextInputType.text
                                : const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: StudioTextField(
                            controller: _ticketPriceCtrl,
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
                    if (_prizeType == 'objeto') ...[
                      const SizedBox(height: 14),
                      StudioTextField(
                        controller: _prizeImageUrlCtrl,
                        label: 'Imagem PNG do Prêmio (Transparente)',
                        hint: 'https://...',
                        icon: FontAwesomeIcons.image,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final url = await AdminUploadUtil.pickAndUploadPng(
                            context,
                          );
                          if (url != null && mounted) {
                            setState(() => _prizeImageUrlCtrl.text = url);
                          }
                        },
                        icon: const FaIcon(
                          FontAwesomeIcons.cloudArrowUp,
                          size: 13,
                          color: AppColors.amareloVale,
                        ),
                        label: Text(
                          'ENVIAR PNG DO PRÊMIO',
                          style: GoogleFonts.cinzel(
                            color: AppColors.amareloVale,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppColors.amareloVale.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _buildChoiceLabel('DIFICULDADE & STATUS'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ['Fácil', 'Média', 'Difícil', 'Extrema'].map((d) {
                        final selected = _difficulty == d;
                        return ChoiceChip(
                          label: Text(
                            d.toUpperCase(),
                            style: GoogleFonts.cinzel(
                              fontSize: 10.5,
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
                          onSelected: (_) => setState(() => _difficulty = d),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: EnigmaStudioTokens.surfaceDeep,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: EnigmaStudioTokens.border),
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'PUBLICAR IMEDIATAMENTE',
                          style: GoogleFonts.cinzel(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          _status == 'open'
                              ? 'Visível para os caçadores no app.'
                              : 'Salvo como rascunho no estúdio.',
                          style: GoogleFonts.inter(
                            color: EnigmaStudioTokens.mutedText,
                            fontSize: 11.5,
                          ),
                        ),
                        activeThumbColor: AppColors.verdeVale,
                        value: _status == 'open',
                        onChanged: (val) {
                          setState(() => _status = val ? 'open' : 'draft');
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                    StudioPrimaryButton(
                      label: _isEdit ? 'SALVAR ALTERAÇÕES' : 'CRIAR EVENTO',
                      icon: FontAwesomeIcons.check,
                      backgroundColor: AppColors.amareloVale,
                      foregroundColor: Colors.black,
                      isLoading: _isSaving,
                      onPressed: _save,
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

  Widget _buildChoiceLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.cinzel(
        color: EnigmaStudioTokens.mutedText,
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _SelectableOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final FaIconData icon;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  const _SelectableOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: 0.14)
              : EnigmaStudioTokens.surfaceDeep,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accentColor : EnigmaStudioTokens.border,
            width: selected ? 1.5 : 1.1,
          ),
        ),
        child: Row(
          children: [
            FaIcon(
              icon,
              size: 16,
              color: selected ? accentColor : EnigmaStudioTokens.mutedText,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cinzel(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: EnigmaStudioTokens.mutedText,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
