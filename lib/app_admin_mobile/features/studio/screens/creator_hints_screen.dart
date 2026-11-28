import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/admin/utils/admin_upload_util.dart';
import 'package:oenigma/app_admin_mobile/features/studio/repositories/creator_repository.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Banco de Pistas (Hints) mobile-first do Studio Creator.
class CreatorHintsScreen extends ConsumerStatefulWidget {
  const CreatorHintsScreen({super.key});

  @override
  ConsumerState<CreatorHintsScreen> createState() => _CreatorHintsScreenState();
}

class _CreatorHintsScreenState extends ConsumerState<CreatorHintsScreen> {
  bool _isLoading = true;
  String _filter = 'todas'; // 'todas', 'livres', 'vinculadas'
  List<ParseObject> _hints = [];

  @override
  void initState() {
    super.initState();
    _loadHints();
  }

  Future<void> _loadHints() async {
    setState(() => _isLoading = true);
    try {
      final hints = await ref.read(creatorRepositoryProvider).fetchHints();
      if (mounted) {
        setState(() {
          _hints = hints;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        showStudioSnackBar(context, 'Erro ao carregar dicas: $e', isError: true);
      }
    }
  }

  List<ParseObject> get _filteredHints {
    return _hints.where((h) {
      final linked = h.get<String>('linkedEnigmaId') ?? '';
      if (_filter == 'livres') return linked.isEmpty;
      if (_filter == 'vinculadas') return linked.isNotEmpty;
      return true;
    }).toList();
  }

  Future<void> _openHintEditor({ParseObject? hint}) async {
    final isEdit = hint != null;
    final descCtrl = TextEditingController(
      text: hint?.get<String>('description') ?? hint?.get<String>('title') ?? '',
    );
    final orderCtrl = TextEditingController(
      text: (hint?.get<num>('order')?.toInt() ?? 1).toString(),
    );
    final priceCtrl = TextEditingController(
      text: (hint?.get<num>('price')?.toDouble() ?? 1.99).toStringAsFixed(2),
    );
    final contentUrlCtrl = TextEditingController(
      text: hint?.get<String>('contentUrl') ?? '',
    );
    String type = hint?.get<String>('type') ?? 'text';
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
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const StudioIconBadge(
                        icon: FontAwesomeIcons.lightbulb,
                        color: AppColors.amareloVale,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isEdit ? 'EDITAR PISTA' : 'NOVA PISTA',
                          style: GoogleFonts.cinzel(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      StudioCircleIconButton(
                        icon: FontAwesomeIcons.xmark,
                        onTap: () => Navigator.of(ctx).pop(false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      _typeChoice('text', 'TEXTO', FontAwesomeIcons.fileLines, type, (v) {
                        setSheetState(() => type = v);
                      }),
                      _typeChoice('image', 'IMAGEM', FontAwesomeIcons.image, type, (v) {
                        setSheetState(() => type = v);
                      }),
                      _typeChoice('audio', 'ÁUDIO', FontAwesomeIcons.headphones, type, (v) {
                        setSheetState(() => type = v);
                      }),
                    ],
                  ),
                  const SizedBox(height: 14),
                  StudioTextField(
                    controller: descCtrl,
                    label: 'Conteúdo da Pista *',
                    hint: 'Escreva a dica que ajudará o caçador...',
                    icon: FontAwesomeIcons.featherPointed,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        width: 100,
                        child: StudioTextField(
                          controller: orderCtrl,
                          label: 'Ordem',
                          hint: '1',
                          icon: FontAwesomeIcons.listOl,
                          useOrbitron: true,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StudioTextField(
                          controller: priceCtrl,
                          label: 'Valor (R\$)',
                          hint: '0.00 = Gratuita',
                          icon: FontAwesomeIcons.coins,
                          iconColor: AppColors.amareloVale,
                          useOrbitron: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (type != 'text') ...[
                    const SizedBox(height: 12),
                    StudioTextField(
                      controller: contentUrlCtrl,
                      label: type == 'image' ? 'URL da Imagem' : 'URL do Áudio',
                      hint: 'https://...',
                      icon: FontAwesomeIcons.link,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final url = type == 'image'
                            ? await AdminUploadUtil.pickAndUploadImage(ctx)
                            : await AdminUploadUtil.pickAndUploadAudio(ctx);
                        if (url != null) {
                          setSheetState(() => contentUrlCtrl.text = url);
                        }
                      },
                      icon: const FaIcon(
                        FontAwesomeIcons.cloudArrowUp,
                        size: 13,
                        color: AppColors.verdeVale,
                      ),
                      label: Text(
                        type == 'image' ? 'ENVIAR IMAGEM' : 'ENVIAR ÁUDIO',
                        style: GoogleFonts.cinzel(
                          color: AppColors.verdeVale,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  StudioPrimaryButton(
                    label: isEdit ? 'SALVAR ALTERAÇÕES' : 'SALVAR PISTA',
                    icon: FontAwesomeIcons.check,
                    backgroundColor: AppColors.amareloVale,
                    foregroundColor: Colors.black,
                    isLoading: isSaving,
                    onPressed: () async {
                      if (descCtrl.text.trim().isEmpty) {
                        showStudioSnackBar(
                          ctx,
                          'Informe o texto da pista.',
                          isError: true,
                        );
                        return;
                      }
                      setSheetState(() => isSaving = true);
                      try {
                        final price = double.tryParse(
                              priceCtrl.text.replaceAll(',', '.').trim(),
                            ) ??
                            0.0;
                        await ref.read(creatorRepositoryProvider).saveHint(
                          hintId: hint?.objectId,
                          data: {
                            'order': int.tryParse(orderCtrl.text.trim()) ?? 1,
                            'description': descCtrl.text.trim(),
                            'title': descCtrl.text.trim().split('\n').first,
                            'price': price,
                            'type': type,
                            if (contentUrlCtrl.text.trim().isNotEmpty)
                              'contentUrl': contentUrlCtrl.text.trim(),
                          },
                        );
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
            ),
          );
        },
      ),
    );

    if (saved == true) {
      await _loadHints();
    }
  }

  Widget _typeChoice(
    String value,
    String label,
    FaIconData icon,
    String current,
    ValueChanged<String> onSelect,
  ) {
    final selected = value == current;
    return ChoiceChip(
      avatar: FaIcon(
        icon,
        size: 11,
        color: selected ? Colors.black : AppColors.verdeVale,
      ),
      label: Text(
        label,
        style: GoogleFonts.cinzel(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.black : Colors.white,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.amareloVale,
      backgroundColor: EnigmaStudioTokens.surfaceDeep,
      onSelected: (_) => onSelect(value),
    );
  }

  Future<void> _deleteHint(ParseObject hint) async {
    final confirmed = await showStudioConfirmDialog(
      context,
      title: 'Excluir Pista?',
      message: 'Deseja remover esta pista do seu banco do estúdio?',
      confirmLabel: 'EXCLUIR',
    );
    if (!confirmed) return;

    try {
      await ref.read(creatorRepositoryProvider).deleteHint(hint.objectId!);
      await _loadHints();
    } catch (e) {
      if (mounted) {
        showStudioSnackBar(context, 'Erro ao excluir: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hints = _filteredHints;

    return StudioScaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openHintEditor(),
        backgroundColor: AppColors.amareloVale,
        foregroundColor: Colors.black,
        icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
        label: Text(
          'NOVA DICA',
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
            title: 'BANCO DE PISTAS',
            badgeLabel: 'SEGREDOS & DICAS',
            badgeIcon: FontAwesomeIcons.lightbulb,
            badgeColor: AppColors.amareloVale,
            showBackButton: false,
            trailing: StudioCircleIconButton(
              icon: FontAwesomeIcons.arrowsRotate,
              iconColor: AppColors.verdeVale,
              onTap: _loadHints,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.amareloVale,
              backgroundColor: EnigmaStudioTokens.surface,
              onRefresh: _loadHints,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                children: [
                  Row(
                    children: [
                      _filterChip('todas', 'TODAS'),
                      const SizedBox(width: 8),
                      _filterChip('livres', 'LIVRES'),
                      const SizedBox(width: 8),
                      _filterChip('vinculadas', 'VINCULADAS'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  StudioSectionTitle(
                    title: 'Pistas do Criador',
                    icon: FontAwesomeIcons.scroll,
                    trailingLabel: '${hints.length}',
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
                  else if (hints.isEmpty)
                    StudioCard(
                      padding: const EdgeInsets.symmetric(
                        vertical: 30,
                        horizontal: 20,
                      ),
                      child: Column(
                        children: [
                          const StudioIconBadge(
                            icon: FontAwesomeIcons.lightbulb,
                            color: AppColors.amareloVale,
                            size: 52,
                            iconSize: 22,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'NENHUMA PISTA ENCONTRADA',
                            style: GoogleFonts.cinzel(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Crie pistas estratégicas e vincule-as aos seus enigmas.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: EnigmaStudioTokens.mutedText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...hints.map(_buildHintCard),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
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
          ),
        ),
      ),
    );
  }

  Widget _buildHintCard(ParseObject hint) {
    final desc =
        hint.get<String>('description') ?? hint.get<String>('title') ?? '';
    final price = hint.get<num>('price')?.toDouble() ?? 0.0;
    final type = hint.get<String>('type') ?? 'text';
    final hintOrder = hint.get<num>('order')?.toInt() ?? 1;
    final linkedEnigmaId = hint.get<String>('linkedEnigmaId') ?? '';
    final linkedEventName = hint.get<String>('linkedEventName') ?? '';

    final icon = type == 'image'
        ? FontAwesomeIcons.image
        : (type == 'audio'
            ? FontAwesomeIcons.headphones
            : FontAwesomeIcons.fileLines);

    return StudioCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => _openHintEditor(hint: hint),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StudioIconBadge(icon: icon, color: AppColors.amareloVale),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  desc,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StudioPill(
                      label: '#$hintOrder',
                      icon: FontAwesomeIcons.listOl,
                      color: AppColors.verdeVale,
                      useOrbitron: true,
                    ),
                    StudioPill(
                      label: price > 0
                          ? 'R\$ ${price.toStringAsFixed(2)}'
                          : 'GRÁTIS',
                      icon: FontAwesomeIcons.coins,
                      color: AppColors.amareloVale,
                      useOrbitron: price > 0,
                    ),
                    StudioPill(
                      label: linkedEnigmaId.isNotEmpty
                          ? (linkedEventName.isNotEmpty
                              ? linkedEventName
                              : 'VINCULADA')
                          : 'DISPONÍVEL',
                      icon: linkedEnigmaId.isNotEmpty
                          ? FontAwesomeIcons.link
                          : FontAwesomeIcons.circleDot,
                      color: linkedEnigmaId.isNotEmpty
                          ? AppColors.verdeVale
                          : EnigmaStudioTokens.mutedText,
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _deleteHint(hint),
            icon: const FaIcon(
              FontAwesomeIcons.trashCan,
              size: 14,
              color: AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}
