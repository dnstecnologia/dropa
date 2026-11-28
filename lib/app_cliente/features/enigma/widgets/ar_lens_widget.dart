import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:oenigma/app_cliente/features/enigma/services/decoy_location_service.dart';
import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Lente de Realidade Aumentada (substitui a Bússola tradicional):
/// Projeta o marcador espacial do alvo sobre a câmera ao vivo com distância e guia direcional.
class ArLensWidget extends StatefulWidget {
  final double targetLatitude;
  final double targetLongitude;
  final int durationSeconds;
  final VoidCallback onTimeUp;
  final Function(int) onTick;
  final bool isCompact;
  final VoidCallback? onExpand;
  final List<DecoyTarget>? targets;
  final bool enableToolTimer;

  const ArLensWidget({
    super.key,
    required this.targetLatitude,
    required this.targetLongitude,
    required this.durationSeconds,
    required this.onTimeUp,
    required this.onTick,
    this.isCompact = true,
    this.onExpand,
    this.targets,
    this.enableToolTimer = true,
  });

  @override
  State<ArLensWidget> createState() => _ArLensWidgetState();
}

class _ArLensWidgetState extends State<ArLensWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final ValueNotifier<int> _remainingSecondsNotifier;
  MobileScannerController? _cameraController;

  double _currentHeading = 0.0;
  double _manualHeadingOffset = 0.0;
  bool _hasCompassSensor = true;
  bool _cameraReady = false;
  Position? _currentPosition;

  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<CompassEvent>? _compassSubscription;
  Timer? _countdownTimer;

  bool _wasLockedOn = false;
  int _selectedTargetIndex = 0;
  final Set<int> _checkedTargetIndexes = {};

  List<DecoyTarget> get _effectiveTargets {
    if (widget.targets != null && widget.targets!.isNotEmpty) {
      return widget.targets!;
    }
    return [
      DecoyTarget(
        index: 1,
        label: 'Sinal 1',
        latitude: widget.targetLatitude,
        longitude: widget.targetLongitude,
        isReal: true,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _remainingSecondsNotifier = ValueNotifier<int>(widget.durationSeconds);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    if (!kIsWeb) {
      _cameraController = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
      _cameraReady = true;
    }

    _initSensorsFast();
    _startTimer();
  }

  void _startTimer() {
    final initial = _remainingSecondsNotifier.value;
    if (!widget.enableToolTimer || initial <= 0) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final next = _remainingSecondsNotifier.value - 1;
      _remainingSecondsNotifier.value = next;
      widget.onTick(next);
      if (next <= 0) {
        timer.cancel();
        widget.onTimeUp();
      }
    });
  }

  Future<void> _initSensorsFast() async {
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null && mounted) {
        setState(() => _currentPosition = lastKnown);
      }
    } catch (_) {}

    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        _positionSubscription?.cancel();
        _positionSubscription = Geolocator.getPositionStream(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
            distanceFilter: kIsWeb ? 0 : 2,
          ),
        ).listen(
          (pos) {
            if (mounted) setState(() => _currentPosition = pos);
          },
          onError: (_) {},
        );
      }
    } catch (_) {}

    if (!kIsWeb && FlutterCompass.events != null) {
      try {
        _compassSubscription = FlutterCompass.events!.listen(
          (event) {
            final heading = event.heading;
            if (mounted && heading != null) {
              if ((heading - _currentHeading).abs() >= 1.2) {
                setState(() {
                  _hasCompassSensor = true;
                  _currentHeading = heading;
                });
              }
            }
          },
          onError: (_) {
            if (mounted) setState(() => _hasCompassSensor = false);
          },
        );
      } catch (_) {
        if (mounted) setState(() => _hasCompassSensor = false);
      }
    } else {
      _hasCompassSensor = false;
    }
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _compassSubscription?.cancel();
    _countdownTimer?.cancel();
    _pulseController.dispose();
    _remainingSecondsNotifier.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  String _formatTime(int seconds) {
    final safe = math.max(0, seconds);
    final int min = safe ~/ 60;
    final int sec = safe % 60;
    return '${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  double _distanceTo(DecoyTarget target) {
    if (_currentPosition == null) return 120.0;
    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      target.latitude,
      target.longitude,
    );
  }

  double _bearingTo(DecoyTarget target) {
    if (_currentPosition == null) return 0.0;
    return Geolocator.bearingBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      target.latitude,
      target.longitude,
    );
  }

  @override
  Widget build(BuildContext context) {
    final targets = _effectiveTargets;
    if (_selectedTargetIndex >= targets.length) {
      _selectedTargetIndex = 0;
    }
    final activeTarget = targets[_selectedTargetIndex];
    final distance = _distanceTo(activeTarget);
    final bearing = _bearingTo(activeTarget);

    final double effectiveHeading = (kIsWeb || !_hasCompassSensor)
        ? (_currentHeading + _manualHeadingOffset) % 360
        : _currentHeading;

    double diffDegrees = (bearing - effectiveHeading) % 360;
    if (diffDegrees > 180) diffDegrees -= 360;
    if (diffDegrees < -180) diffDegrees += 360;

    final bool isInFov = diffDegrees.abs() <= 40.0;
    final bool isLockedOn = diffDegrees.abs() <= 12.0;

    if (isLockedOn && !_wasLockedOn) {
      _wasLockedOn = true;
      HapticFeedback.selectionClick();
      SoundService.playScan();
    } else if (!isLockedOn && _wasLockedOn) {
      _wasLockedOn = false;
    }

    final double frameHeight = widget.isCompact ? 390.0 : 540.0;

    return Container(
      height: frameHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLockedOn ? AppColors.verdeVale : const Color(0xFF1E3A45),
          width: isLockedOn ? 1.6 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (isLockedOn ? AppColors.verdeVale : Colors.black)
                .withValues(alpha: isLockedOn ? 0.25 : 0.4),
            blurRadius: isLockedOn ? 18 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            children: [
              // 1. Cabeçalho AR
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AppColors.amareloVale.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.amareloVale.withValues(alpha: 0.5),
                          ),
                        ),
                        child: const FaIcon(
                          FontAwesomeIcons.eye,
                          color: AppColors.amareloVale,
                          size: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'VISÃO AR',
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Aponte a câmera ao redor. Se o sensor oscilar, mova o celular em "8" no ar.',
                              ),
                              backgroundColor: AppColors.verdeVale,
                              duration: Duration(seconds: 4),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C1417),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const FaIcon(
                                FontAwesomeIcons.infinity,
                                size: 9.5,
                                color: AppColors.amareloVale,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Calibrar',
                                style: GoogleFonts.inter(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.onExpand != null) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            SoundService.playClick();
                            widget.onExpand!();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF18252E),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF1E3A45)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const FaIcon(
                                  FontAwesomeIcons.expand,
                                  color: Color(0xFF00A4B4),
                                  size: 10,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'EXPANDIR',
                                  style: GoogleFonts.cinzel(
                                    color: const Color(0xFF00A4B4),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),

              if (targets.length > 1) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 30,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: targets.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final isSel = idx == _selectedTargetIndex;
                      final isChecked = _checkedTargetIndexes.contains(idx);
                      final d = _distanceTo(targets[idx]).round();
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          SoundService.playClick();
                          setState(() => _selectedTargetIndex = idx);
                        },
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          setState(() {
                            if (isChecked) {
                              _checkedTargetIndexes.remove(idx);
                            } else {
                              _checkedTargetIndexes.add(idx);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSel
                                ? AppColors.amareloVale
                                : const Color(0xFF0C1417),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSel
                                  ? AppColors.amareloVale
                                  : (isChecked
                                        ? AppColors.verdeVale.withValues(alpha: 0.45)
                                        : Colors.white.withValues(alpha: 0.14)),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isChecked) ...[
                                FaIcon(
                                  FontAwesomeIcons.check,
                                  size: 9,
                                  color: isSel ? Colors.black : AppColors.verdeVale,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                'Sinal ${idx + 1} • ${d}m',
                                style: GoogleFonts.inter(
                                  color: isSel
                                      ? Colors.black
                                      : (isChecked ? Colors.white54 : Colors.white70),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  decoration: isChecked
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 8),

              // 2. VIEWPORT DE REALIDADE AUMENTADA (Câmera + HUD Espacial)
              Expanded(
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    if (kIsWeb || !_hasCompassSensor) {
                      setState(() {
                        _manualHeadingOffset =
                            (_manualHeadingOffset + details.delta.dx * 0.6) % 360;
                      });
                    }
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final h = constraints.maxHeight;
                        final normalizedX =
                            (diffDegrees.clamp(-40.0, 40.0) / 40.0);
                        final beaconCenterX = (w / 2) + normalizedX * (w * 0.36);

                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            // Fundo: Câmera real ou Grade Tática AR (Web/Fallback)
                            if (_cameraReady && _cameraController != null)
                              MobileScanner(
                                controller: _cameraController!,
                                onDetect: (_) {},
                                errorBuilder: (ctx, err) =>
                                    _buildFallbackGridBackdrop(),
                              )
                            else
                              _buildFallbackGridBackdrop(),

                            // Vinheta escura para leitura nítida do HUD
                            Container(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.transparent,
                                    const Color(0xFF070C0F).withValues(alpha: 0.65),
                                  ],
                                  radius: 0.95,
                                ),
                              ),
                            ),

                            // Mira central fixa
                            Center(
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: (isLockedOn
                                            ? AppColors.verdeVale
                                            : Colors.white)
                                        .withValues(alpha: 0.35),
                                    width: 1.2,
                                  ),
                                ),
                                child: Center(
                                  child: Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isLockedOn
                                          ? AppColors.verdeVale
                                          : AppColors.amareloVale,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Marcador AR Flutuante quando dentro do campo de visão
                            if (isInFov)
                              AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, _) {
                                  final pulse =
                                      1.0 + (_pulseController.value * 0.08);
                                  return Positioned(
                                    left: (beaconCenterX - 66).clamp(8.0, w - 140),
                                    top: (h * 0.24),
                                    child: Transform.scale(
                                      scale: pulse,
                                      child: Container(
                                        width: 132,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0E171D)
                                              .withValues(alpha: 0.88),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: isLockedOn
                                                ? AppColors.verdeVale
                                                : AppColors.amareloVale,
                                            width: isLockedOn ? 1.8 : 1.3,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: (isLockedOn
                                                      ? AppColors.verdeVale
                                                      : AppColors.amareloVale)
                                                  .withValues(alpha: 0.32),
                                              blurRadius: 14,
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            FaIcon(
                                              isLockedOn
                                                  ? FontAwesomeIcons.bullseye
                                                  : FontAwesomeIcons.gem,
                                              size: 18,
                                              color: isLockedOn
                                                  ? AppColors.verdeVale
                                                  : AppColors.amareloVale,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'SINAL ${_selectedTargetIndex + 1}',
                                              style: GoogleFonts.cinzel(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            Text(
                                              '${distance.round()} m',
                                              style: GoogleFonts.orbitron(
                                                color: isLockedOn
                                                    ? AppColors.verdeVale
                                                    : AppColors.amareloVale,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            if (isLockedOn)
                                              Text(
                                                'NA MIRA!',
                                                style: GoogleFonts.inter(
                                                  color: AppColors.verdeVale,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              )
                            else
                              // Guia direcional quando fora da tela
                              Positioned(
                                top: h * 0.40,
                                left: diffDegrees < 0 ? 12 : null,
                                right: diffDegrees > 0 ? 12 : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0E171D)
                                        .withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.amareloVale,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (diffDegrees < 0)
                                        const FaIcon(
                                          FontAwesomeIcons.chevronLeft,
                                          size: 12,
                                          color: AppColors.amareloVale,
                                        ),
                                      if (diffDegrees < 0)
                                        const SizedBox(width: 6),
                                      Text(
                                        'VIRE ${diffDegrees.abs().round()}°',
                                        style: GoogleFonts.orbitron(
                                          color: AppColors.amareloVale,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (diffDegrees > 0)
                                        const SizedBox(width: 6),
                                      if (diffDegrees > 0)
                                        const FaIcon(
                                          FontAwesomeIcons.chevronRight,
                                          size: 12,
                                          color: AppColors.amareloVale,
                                        ),
                                    ],
                                  ),
                                ),
                              ),

                            if (kIsWeb || !_hasCompassSensor)
                              Positioned(
                                bottom: 8,
                                left: 12,
                                right: 12,
                                child: Text(
                                  'Arraste horizontalmente para simular giro da câmera',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    color: Colors.white54,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // 3. Barra Inferior (Distância + Status + Timer isolado)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      FaIcon(
                        isLockedOn
                            ? FontAwesomeIcons.bullseye
                            : FontAwesomeIcons.locationArrow,
                        color: isLockedOn
                            ? AppColors.verdeVale
                            : const Color(0xFF00A4B4),
                        size: 12,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '${distance.toInt()} M',
                        style: GoogleFonts.orbitron(
                          color: isLockedOn ? AppColors.verdeVale : Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isLockedOn
                            ? 'ALVO LOCALIZADO'
                            : '${effectiveHeading.toInt()}° AR',
                        maxLines: 1,
                        style: GoogleFonts.orbitron(
                          color: isLockedOn
                              ? AppColors.verdeVale
                              : AppColors.cinzaMedio,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: _remainingSecondsNotifier,
                    builder: (context, remaining, _) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1708),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.amareloVale.withValues(alpha: 0.5),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FaIcon(
                              widget.enableToolTimer
                                  ? FontAwesomeIcons.hourglassHalf
                                  : FontAwesomeIcons.infinity,
                              color: AppColors.amareloVale,
                              size: 10,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              widget.enableToolTimer
                                  ? _formatTime(remaining)
                                  : 'ILIMITADO',
                              style: GoogleFonts.orbitron(
                                color: AppColors.amareloVale,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackGridBackdrop() {
    return RepaintBoundary(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A1217), Color(0xFF102029)],
          ),
        ),
        child: CustomPaint(painter: _ArHudGridPainter()),
      ),
    );
  }
}

class _ArHudGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF00A4B4).withValues(alpha: 0.14)
      ..strokeWidth = 1;
    const step = 36.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
