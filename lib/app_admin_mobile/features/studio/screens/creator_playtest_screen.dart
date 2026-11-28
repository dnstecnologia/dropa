import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

/// Simulador de Playtest em Campo para o Criador:
/// Valida distância real GPS (< 150m), leitura de QR físico e respostas aceitas localmente
/// sem consumir carteira ou afetar estatísticas/ranking.
class CreatorPlaytestScreen extends StatefulWidget {
  final ParseObject event;
  final List<ParseObject> enigmas;

  const CreatorPlaytestScreen({
    super.key,
    required this.event,
    required this.enigmas,
  });

  @override
  State<CreatorPlaytestScreen> createState() => _CreatorPlaytestScreenState();
}

class _CreatorPlaytestScreenState extends State<CreatorPlaytestScreen> {
  int _selectedIndex = 0;
  final TextEditingController _answerCtrl = TextEditingController();
  StreamSubscription<Position>? _posSub;
  Position? _currentPos;
  String? _gpsError;
  bool? _lastValidationSuccess;
  String? _lastValidationMessage;

  @override
  void initState() {
    super.initState();
    _initGps();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _initGps() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (mounted) setState(() => _gpsError = 'GPS do dispositivo desativado.');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _gpsError = 'Permissão de GPS negada.');
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      if (mounted) setState(() => _currentPos = pos);

      _posSub?.cancel();
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1,
        ),
      ).listen((p) {
        if (mounted) {
          setState(() {
            _currentPos = p;
            _gpsError = null;
          });
        }
      });
    } catch (e) {
      if (mounted) setState(() => _gpsError = 'Erro GPS: $e');
    }
  }

  String _normalize(String raw) {
    const withDiacritics = 'ÀÁÂÃÄÅàáâãäåÈÉÊËèéêëÌÍÎÏìíîïÒÓÔÕÖØòóôõöøÙÚÛÜùúûüÇçÑñ';
    const without =        'AAAAAAaaaaaaEEEEeeeeIIIIiiiiOOOOOOooooooUUUUuuuuCcNn';
    var res = raw;
    for (int i = 0; i < withDiacritics.length; i++) {
      res = res.replaceAll(withDiacritics[i], without[i]);
    }
    return res
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  ({double lat, double lng})? _extractTargetCoords(ParseObject enigma) {
    final gp = enigma.get<ParseGeoPoint>('location');
    if (gp != null) {
      return (lat: gp.latitude, lng: gp.longitude);
    }
    for (final key in ['compassCoords', 'mapCoords', 'code']) {
      final raw = enigma.get<String>(key);
      if (raw != null && raw.contains(',')) {
        final parts = raw.split(',');
        if (parts.length == 2) {
          final lat = double.tryParse(parts[0].trim());
          final lng = double.tryParse(parts[1].trim());
          if (lat != null && lng != null) return (lat: lat, lng: lng);
        }
      }
    }
    return null;
  }

  void _validateLocal(ParseObject enigma, [String? overrideGuess]) {
    final guess = _normalize(overrideGuess ?? _answerCtrl.text);
    final primaryRaw = enigma.get<String>('code') ?? '';
    final primary = _normalize(primaryRaw);
    final rawAccepted = enigma.get<List<dynamic>>('acceptedAnswers') ?? [];
    final acceptedList = rawAccepted.map((e) => _normalize(e.toString())).toList();

    final coords = _extractTargetCoords(enigma);
    double? dist;
    if (coords != null && _currentPos != null) {
      dist = Geolocator.distanceBetween(
        _currentPos!.latitude,
        _currentPos!.longitude,
        coords.lat,
        coords.lng,
      );
    }

    if (guess.isEmpty) {
      setState(() {
        _lastValidationSuccess = false;
        _lastValidationMessage = 'Digite ou escaneie uma resposta para testar.';
      });
      return;
    }

    final matchedPrimary = primary.isNotEmpty && guess == primary;
    final matchedAltIndex = acceptedList.indexWhere((a) => a.isNotEmpty && a == guess);

    if (matchedPrimary || matchedAltIndex != -1) {
      final gpsNote = dist != null
          ? (dist <= 150
              ? ' • GPS dentro do raio (${dist.round()}m <= 150m)'
              : ' • Atenção: você está a ${dist.round()}m (> 150m em produção)')
          : '';
      setState(() {
        _lastValidationSuccess = true;
        _lastValidationMessage = matchedPrimary
            ? 'VÁLIDO pelo código principal!$gpsNote'
            : 'VÁLIDO pela variação aceita #${matchedAltIndex + 1}!$gpsNote';
      });
    } else {
      setState(() {
        _lastValidationSuccess = false;
        _lastValidationMessage =
            'Não corresponde ao código principal nem às variações aceitas.';
      });
    }
  }

  Future<void> _scanQrTest(ParseObject enigma) async {
    final scanned = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: EnigmaStudioTokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: EnigmaStudioTokens.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'LER QR CODE EM CAMPO',
                style: GoogleFonts.cinzel(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: 260,
                height: 260,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: MobileScanner(
                    onDetect: (capture) {
                      final code = capture.barcodes.firstOrNull?.rawValue;
                      if (code != null && code.isNotEmpty) {
                        Navigator.of(ctx).pop(code);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCELAR'),
              ),
            ],
          ),
        ),
      ),
    );

    if (scanned != null && mounted) {
      _answerCtrl.text = scanned;
      _validateLocal(enigma, scanned);
    }
  }

  @override
  Widget build(BuildContext context) {
    final eventTitle =
        widget.event.get<String>('title') ?? widget.event.get<String>('name') ?? 'Evento';

    if (widget.enigmas.isEmpty) {
      return StudioScaffold(
        body: Column(
          children: [
            StudioGlassHeader(
              title: 'PLAYTEST: $eventTitle',
              badgeLabel: 'SIMULADOR SEGURO',
              badgeIcon: FontAwesomeIcons.vial,
              badgeColor: AppColors.amareloVale,
            ),
            const Expanded(
              child: Center(
                child: Text(
                  'Crie ao menos 1 enigma antes de iniciar o Playtest.',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final enigma = widget.enigmas[_selectedIndex.clamp(0, widget.enigmas.length - 1)];
    final title = (enigma.get<String>('title') ?? '').trim();
    final instruction = (enigma.get<String>('instruction') ?? '').trim();
    final order = enigma.get<num>('order')?.toInt() ?? (_selectedIndex + 1);
    final coords = _extractTargetCoords(enigma);

    double? distanceMeters;
    if (coords != null && _currentPos != null) {
      distanceMeters = Geolocator.distanceBetween(
        _currentPos!.latitude,
        _currentPos!.longitude,
        coords.lat,
        coords.lng,
      );
    }

    return StudioScaffold(
      body: Column(
        children: [
          StudioGlassHeader(
            title: 'PLAYTEST: $eventTitle',
            badgeLabel: 'SANDBOX EM CAMPO',
            badgeIcon: FontAwesomeIcons.vial,
            badgeColor: AppColors.amareloVale,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                StudioCard(
                  borderColor: AppColors.amareloVale.withValues(alpha: 0.45),
                  child: Row(
                    children: [
                      const StudioIconBadge(
                        icon: FontAwesomeIcons.shieldHalved,
                        color: AppColors.amareloVale,
                        size: 36,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Simulação local segura: não cobra moedas, não grava tentativas e não altera ranking.',
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.enigmas.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final item = widget.enigmas[idx];
                      final o = item.get<num>('order')?.toInt() ?? (idx + 1);
                      final selected = idx == _selectedIndex;
                      return ChoiceChip(
                        label: Text(
                          'Enigma #$o',
                          style: GoogleFonts.cinzel(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.black : Colors.white,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppColors.amareloVale,
                        backgroundColor: EnigmaStudioTokens.surface,
                        onSelected: (_) {
                          setState(() {
                            _selectedIndex = idx;
                            _lastValidationSuccess = null;
                            _lastValidationMessage = null;
                            _answerCtrl.clear();
                          });
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                StudioCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          StudioPill(
                            label: 'ENIGMA #$order',
                            icon: FontAwesomeIcons.puzzlePiece,
                            color: AppColors.verdeVale,
                          ),
                          const Spacer(),
                          if (distanceMeters != null)
                            StudioPill(
                              label: '${distanceMeters.round()}m do alvo',
                              icon: FontAwesomeIcons.locationArrow,
                              color: distanceMeters <= 150
                                  ? AppColors.verdeVale
                                  : AppColors.amareloVale,
                              useOrbitron: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        title.isNotEmpty ? title : 'Enigma #$order',
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        instruction.isNotEmpty
                            ? instruction
                            : 'Sem texto de instrução configurado.',
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      if (_gpsError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _gpsError!,
                          style: GoogleFonts.inter(
                            color: AppColors.danger,
                            fontSize: 11.5,
                          ),
                        ),
                      ] else if (_currentPos != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'GPS atual: ${_currentPos!.latitude.toStringAsFixed(5)}, ${_currentPos!.longitude.toStringAsFixed(5)} (±${_currentPos!.accuracy.round()}m)',
                          style: GoogleFonts.orbitron(
                            color: EnigmaStudioTokens.mutedText,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                StudioCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const StudioSectionTitle(
                        title: 'Testar Validação',
                        icon: FontAwesomeIcons.vialCircleCheck,
                      ),
                      const SizedBox(height: 12),
                      StudioTextField(
                        controller: _answerCtrl,
                        label: 'Resposta / Código Lido',
                        hint: 'Digite como o jogador responderia...',
                        icon: FontAwesomeIcons.key,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: StudioPrimaryButton(
                              label: 'VALIDAR TESTE',
                              icon: FontAwesomeIcons.check,
                              onPressed: () => _validateLocal(enigma),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () => _scanQrTest(enigma),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.amareloVale),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                            ),
                            child: const FaIcon(
                              FontAwesomeIcons.qrcode,
                              size: 18,
                              color: AppColors.amareloVale,
                            ),
                          ),
                        ],
                      ),
                      if (_lastValidationMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: (_lastValidationSuccess == true
                                    ? AppColors.verdeVale
                                    : AppColors.danger)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _lastValidationSuccess == true
                                  ? AppColors.verdeVale
                                  : AppColors.danger,
                            ),
                          ),
                          child: Row(
                            children: [
                              FaIcon(
                                _lastValidationSuccess == true
                                    ? FontAwesomeIcons.circleCheck
                                    : FontAwesomeIcons.circleXmark,
                                color: _lastValidationSuccess == true
                                    ? AppColors.verdeVale
                                    : AppColors.danger,
                                size: 15,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _lastValidationMessage!,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
