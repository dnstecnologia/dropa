import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as latlong2;

import 'package:oenigma/app_cliente/features/enigma/services/decoy_location_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/dropa_web_map.dart';

/// Mapa de Perímetro da Expedição: Visão cartográfica tática e raio de 300m.
/// Foco visual no instrumento, sem poluição de texto e com timer no canto inferior direito.
class MapRadiusWidget extends StatefulWidget {
  final double destinationLatitude;
  final double destinationLongitude;
  final bool isCompact;
  final VoidCallback? onExpand;
  final List<DecoyTarget>? targets;
  final int remainingSeconds;
  final bool enableToolTimer;
  final Function(int)? onTick;
  final VoidCallback? onTimeUp;

  const MapRadiusWidget({
    super.key,
    required this.destinationLatitude,
    required this.destinationLongitude,
    this.isCompact = true,
    this.onExpand,
    this.targets,
    this.remainingSeconds = 900,
    this.enableToolTimer = true,
    this.onTick,
    this.onTimeUp,
  });

  @override
  State<MapRadiusWidget> createState() => _MapRadiusWidgetState();
}

class _MapRadiusWidgetState extends State<MapRadiusWidget>
    with SingleTickerProviderStateMixin {
  late LatLng _obfuscatedCenter;
  GoogleMapController? _mapController;
  final fm.MapController _webMapController = fm.MapController();
  bool _webMapReady = false;
  MapType _currentMapType = MapType.normal;
  Position? _currentPosition;
  StreamSubscription<Position>? _positionSubscription;

  late final ValueNotifier<int> _remainingSecondsNotifier;
  Timer? _countdownTimer;
  int _selectedTargetIndex = 0;
  final Set<int> _checkedTargetIndexes = {};
  Set<Marker> _cachedMarkers = {};
  Set<Circle> _cachedCircles = {};

  static const String _darkMapStyle = '''
  [
    { "elementType": "geometry", "stylers": [{"color": "#11181d"}] },
    { "elementType": "labels.text.fill", "stylers": [{"color": "#7c919d"}] },
    { "elementType": "labels.text.stroke", "stylers": [{"color": "#11181d"}] },
    { "featureType": "administrative.locality", "elementType": "labels.text.fill", "stylers": [{"color": "#F3A522"}] },
    { "featureType": "poi", "elementType": "labels.text.fill", "stylers": [{"color": "#007D8A"}] },
    { "featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#0d1b1e"}] },
    { "featureType": "road", "elementType": "geometry", "stylers": [{"color": "#1c2a31"}] },
    { "featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#11181d"}] },
    { "featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#8c9ca9"}] },
    { "featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#005861"}] },
    { "featureType": "road.highway", "elementType": "labels.text.fill", "stylers": [{"color": "#F3A522"}] },
    { "featureType": "water", "elementType": "geometry", "stylers": [{"color": "#081014"}] },
    { "featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#007D8A"}] }
  ]
  ''';

  List<DecoyTarget> get _effectiveTargets {
    if (widget.targets != null && widget.targets!.isNotEmpty) {
      return widget.targets!;
    }
    return [
      DecoyTarget(
        index: 1,
        label: 'Sinal 1',
        latitude: widget.destinationLatitude,
        longitude: widget.destinationLongitude,
        isReal: true,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _remainingSecondsNotifier = ValueNotifier<int>(widget.remainingSeconds);
    _obfuscatedCenter = LatLng(
      widget.destinationLatitude,
      widget.destinationLongitude,
    );
    _rebuildMapOverlays();
    _initLocationFast();
    _startTimer();
  }

  void _startTimer() {
    final initial = _remainingSecondsNotifier.value;
    if (!widget.enableToolTimer || initial <= 0) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final next = _remainingSecondsNotifier.value - 1;
      _remainingSecondsNotifier.value = next;
      widget.onTick?.call(next);
      if (next <= 0) {
        timer.cancel();
        widget.onTimeUp?.call();
      }
    });
  }

  Future<void> _initLocationFast() async {
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null && mounted) {
        setState(() => _currentPosition = lastKnown);
      }
    } catch (_) {}

    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }

      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        _positionSubscription?.cancel();
        _positionSubscription = Geolocator.getPositionStream(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
            distanceFilter: kIsWeb ? 0 : 3,
          ),
        ).listen(
          (pos) {
            if (mounted) setState(() => _currentPosition = pos);
          },
          onError: (_) {},
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _countdownTimer?.cancel();
    _remainingSecondsNotifier.dispose();
    _mapController?.dispose();
    _webMapController.dispose();
    super.dispose();
  }

  void _fitPerimeterView() {
    if (!kIsWeb && _mapController == null) return;
    if (kIsWeb && !_webMapReady) return;
    final targets = _effectiveTargets;
    if (targets.isEmpty) return;

    double minLat = targets.first.latitude;
    double maxLat = targets.first.latitude;
    double minLng = targets.first.longitude;
    double maxLng = targets.first.longitude;

    for (final t in targets) {
      if (t.latitude < minLat) minLat = t.latitude;
      if (t.latitude > maxLat) maxLat = t.latitude;
      if (t.longitude < minLng) minLng = t.longitude;
      if (t.longitude > maxLng) maxLng = t.longitude;
    }
    if (_currentPosition != null) {
      final uLat = _currentPosition!.latitude;
      final uLng = _currentPosition!.longitude;
      if (uLat < minLat) minLat = uLat;
      if (uLat > maxLat) maxLat = uLat;
      if (uLng < minLng) minLng = uLng;
      if (uLng > maxLng) maxLng = uLng;
    }

    if (kIsWeb) {
      _webMapController.fitCamera(
        fm.CameraFit.bounds(
          bounds: fm.LatLngBounds(
            latlong2.LatLng(minLat - 0.0005, minLng - 0.0005),
            latlong2.LatLng(maxLat + 0.0005, maxLng + 0.0005),
          ),
          padding: const EdgeInsets.all(48),
        ),
      );
      return;
    }

    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat - 0.0005, minLng - 0.0005),
          northeast: LatLng(maxLat + 0.0005, maxLng + 0.0005),
        ),
        48,
      ),
    );
  }

  void _rebuildMapOverlays() {
    _cachedMarkers = _buildMarkers();
    _cachedCircles = _buildCircles();
  }

  void _recenterTarget(LatLng target) {
    if (kIsWeb) {
      if (_webMapReady) {
        _webMapController.move(
          latlong2.LatLng(target.latitude, target.longitude),
          16.5,
        );
      }
      return;
    }
    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: target, zoom: 16.5),
        ),
      );
    }
  }

  void _recenterUser() {
    if (_currentPosition == null) return;
    if (kIsWeb) {
      if (_webMapReady) {
        _webMapController.move(
          latlong2.LatLng(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
          ),
          16.5,
        );
      }
      return;
    }
    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
            zoom: 16.5,
          ),
        ),
      );
    }
  }

  void _toggleMapType() {
    setState(() {
      if (_currentMapType == MapType.normal) {
        _currentMapType = MapType.satellite;
      } else if (kIsWeb && _currentMapType == MapType.satellite) {
        _currentMapType = MapType.terrain;
      } else {
        _currentMapType = MapType.normal;
      }
    });
  }

  DropaMapStyle get _webMapStyle {
    switch (_currentMapType) {
      case MapType.satellite:
        return DropaMapStyle.hybrid;
      case MapType.terrain:
        return DropaMapStyle.street;
      default:
        return DropaMapStyle.dark;
    }
  }

  String _formatTime(int seconds) {
    final int min = seconds ~/ 60;
    final int sec = seconds % 60;
    return '${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};
    final targets = _effectiveTargets;

    for (int i = 0; i < targets.length; i++) {
      final t = targets[i];
      final isSel = i == _selectedTargetIndex;
      final isChecked = _checkedTargetIndexes.contains(i);
      markers.add(
        Marker(
          markerId: MarkerId('target_${t.index}'),
          position: LatLng(t.latitude, t.longitude),
          alpha: isChecked ? 0.55 : 1.0,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            isChecked
                ? BitmapDescriptor.hueGreen
                : (isSel ? BitmapDescriptor.hueYellow : BitmapDescriptor.hueCyan),
          ),
          infoWindow: InfoWindow(
            title: isChecked ? 'Sinal #${t.index} (Visitado)' : 'Sinal #${t.index}',
            snippet: isChecked
                ? 'Marcado como já verificado.'
                : 'Eco no perímetro de 300m.',
          ),
          onTap: () {
            setState(() {
              _selectedTargetIndex = i;
              _rebuildMapOverlays();
            });
          },
        ),
      );
    }

    return markers;
  }

  Set<Circle> _buildCircles() {
    final circles = <Circle>{};
    circles.add(
      Circle(
        circleId: const CircleId('relic_perimeter'),
        center: _obfuscatedCenter,
        radius: 300.0,
        fillColor: const Color(0xFF007D8A).withValues(alpha: 0.14),
        strokeColor: const Color(0xFF00A4B4).withValues(alpha: 0.7),
        strokeWidth: 2,
      ),
    );
    return circles;
  }

  List<DropaMapMarker> _buildWebMarkers() {
    final targets = _effectiveTargets;
    return List.generate(targets.length, (i) {
      final t = targets[i];
      final isSel = i == _selectedTargetIndex;
      final isChecked = _checkedTargetIndexes.contains(i);
      final pinColor = isChecked
          ? AppColors.verdeVale
          : (isSel ? AppColors.amareloVale : const Color(0xFF00D4E8));
      return DropaMapMarker(
        id: 'web_target_${t.index}',
        point: latlong2.LatLng(t.latitude, t.longitude),
        width: 72,
        height: 60,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() {
              _selectedTargetIndex = i;
              _rebuildMapOverlays();
            });
          },
          child: DropaTargetPin(
            color: pinColor,
            badgeText: isChecked ? '✓ #${t.index}' : '#${t.index}',
            selected: isSel,
            dimmed: isChecked,
          ),
        ),
      );
    });
  }

  List<DropaMapCircle> _buildWebCircles() {
    return [
      DropaMapCircle(
        point: latlong2.LatLng(
          _obfuscatedCenter.latitude,
          _obfuscatedCenter.longitude,
        ),
        radiusMeters: 300.0,
        fillColor: const Color(0xFF007D8A).withValues(alpha: 0.14),
        strokeColor: const Color(0xFF00A4B4).withValues(alpha: 0.7),
        strokeWidth: 2,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final targets = _effectiveTargets;
    if (_selectedTargetIndex >= targets.length) {
      _selectedTargetIndex = 0;
    }
    final activeTarget = targets[_selectedTargetIndex];

    double distance = 120.0;
    if (_currentPosition != null) {
      distance = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        activeTarget.latitude,
        activeTarget.longitude,
      );
    }

    final double frameHeight = widget.isCompact ? 390.0 : 540.0;

    return Container(
      height: frameHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1E3A45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. CABEÇALHO LIMPO (Apenas Título e Botão Expandir - Sem Timer no Topo)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C242C),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF007D8A).withValues(alpha: 0.5),
                            width: 1,
                          ),
                        ),
                        child: const FaIcon(
                          FontAwesomeIcons.mapLocationDot,
                          color: Color(0xFF00A4B4),
                          size: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'MAPA DA EXPEDIÇÃO',
                        style: GoogleFonts.cinzel(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),

                  // Botão Expandir
                  if (widget.onExpand != null)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onExpand!();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF18252E),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF1E3A45),
                            width: 1,
                          ),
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
              ),

              // 2. SELETOR DE ALVOS (Com distância e marcação de já visitado)
              if (targets.length > 1) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: List.generate(targets.length, (idx) {
                      final isSel = idx == _selectedTargetIndex;
                      final isChecked = _checkedTargetIndexes.contains(idx);
                      final t = targets[idx];
                      final distM = _currentPosition != null
                          ? ' • ${Geolocator.distanceBetween(_currentPosition!.latitude, _currentPosition!.longitude, t.latitude, t.longitude).round()}m'
                          : '';
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedTargetIndex = idx;
                              _rebuildMapOverlays();
                            });
                            _recenterTarget(LatLng(t.latitude, t.longitude));
                          },
                          onLongPress: () {
                            HapticFeedback.mediumImpact();
                            setState(() {
                              if (isChecked) {
                                _checkedTargetIndexes.remove(idx);
                              } else {
                                _checkedTargetIndexes.add(idx);
                              }
                              _rebuildMapOverlays();
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? const Color(0xFF00A4B4)
                                  : const Color(0xFF0C1417),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSel
                                    ? const Color(0xFF00A4B4)
                                    : (isChecked
                                          ? AppColors.verdeVale.withValues(alpha: 0.45)
                                          : Colors.white.withValues(alpha: 0.15)),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isChecked) ...[
                                  FaIcon(
                                    FontAwesomeIcons.check,
                                    size: 8.5,
                                    color: isSel ? Colors.black : AppColors.verdeVale,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  'Sinal ${idx + 1}$distM',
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
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (_checkedTargetIndexes.contains(_selectedTargetIndex)) {
                        _checkedTargetIndexes.remove(_selectedTargetIndex);
                      } else {
                        _checkedTargetIndexes.add(_selectedTargetIndex);
                      }
                      _rebuildMapOverlays();
                    });
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FaIcon(
                        _checkedTargetIndexes.contains(_selectedTargetIndex)
                            ? FontAwesomeIcons.circleCheck
                            : FontAwesomeIcons.circle,
                        size: 11,
                        color: _checkedTargetIndexes.contains(_selectedTargetIndex)
                            ? AppColors.verdeVale
                            : AppColors.cinzaMedio,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _checkedTargetIndexes.contains(_selectedTargetIndex)
                            ? 'Sinal ${_selectedTargetIndex + 1} marcado como visitado'
                            : 'Marcar Sinal ${_selectedTargetIndex + 1} como já verificado',
                        style: GoogleFonts.inter(
                          color: _checkedTargetIndexes.contains(_selectedTargetIndex)
                              ? AppColors.verdeVale
                              : AppColors.cinzaMedio,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 3. MAPA DA EXPEDIÇÃO (HERO PRINCIPAL COM CONTROLES FLUTUANTES)
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      // Placeholder instantâneo
                      Positioned.fill(
                        child: Container(
                          color: const Color(0xFF0A1215),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(
                                  color: Color(0xFF00A4B4),
                                  strokeWidth: 2,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'CARREGANDO MAPA...',
                                  style: GoogleFonts.cinzel(
                                    color: AppColors.cinzaMedio,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Mapa (FlutterMap na Web / GoogleMap nativo no Mobile)
                      if (kIsWeb)
                        DropaWebMap(
                          mapController: _webMapController,
                          initialCenter: latlong2.LatLng(
                            _obfuscatedCenter.latitude,
                            _obfuscatedCenter.longitude,
                          ),
                          initialZoom: 16.0,
                          style: _webMapStyle,
                          markers: _buildWebMarkers(),
                          circles: _buildWebCircles(),
                          userLocation: _currentPosition != null
                              ? latlong2.LatLng(
                                  _currentPosition!.latitude,
                                  _currentPosition!.longitude,
                                )
                              : null,
                          onMapReady: () => _webMapReady = true,
                        )
                      else
                        GoogleMap(
                          initialCameraPosition: CameraPosition(
                            target: _obfuscatedCenter,
                            zoom: 16.0,
                          ),
                          mapType: _currentMapType,
                          myLocationEnabled: true,
                          myLocationButtonEnabled: false,
                          zoomControlsEnabled: false,
                          compassEnabled: true,
                          markers: _cachedMarkers,
                          circles: _cachedCircles,
                          style: _darkMapStyle,
                          onMapCreated: (controller) =>
                              _mapController = controller,
                        ),

                      // Controles Flutuantes do Mapa
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Column(
                          children: [
                            _buildMapFloatingButton(
                              icon: FontAwesomeIcons.layerGroup,
                              onTap: _toggleMapType,
                            ),
                            const SizedBox(height: 6),
                            _buildMapFloatingButton(
                              icon: FontAwesomeIcons.crosshairs,
                              onTap: () => _recenterTarget(
                                LatLng(activeTarget.latitude, activeTarget.longitude),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _buildMapFloatingButton(
                              icon: FontAwesomeIcons.locationArrow,
                              onTap: _recenterUser,
                            ),
                            const SizedBox(height: 6),
                            _buildMapFloatingButton(
                              icon: FontAwesomeIcons.maximize,
                              onTap: _fitPerimeterView,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 6),

              // 4. BARRA INFERIOR (Distância na Esquerda, Raio no Centro, TIMER NO CANTO DIREITO)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Canto Esquerdo: Distância até o alvo
                  Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.circleDot,
                        color: Color(0xFF00A4B4),
                        size: 11,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        '${distance.toInt()} M',
                        style: GoogleFonts.orbitron(
                          color: const Color(0xFF00A4B4),
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),

                  // Centro: Raio de 300m
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.circleNodes,
                            color: AppColors.amareloVale,
                            size: 10,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'RAIO 300M',
                            style: GoogleFonts.cinzel(
                              color: AppColors.amareloVale,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // CANTO DIREITO NA PARTE DE BAIXO: O TIMER DA FERRAMENTA (ISOLADO)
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
                            color: const Color(0xFFF3A522).withValues(alpha: 0.5),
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
                              color: const Color(0xFFF3A522),
                              size: 10,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              widget.enableToolTimer
                                  ? _formatTime(remaining)
                                  : 'ILIMITADO',
                              style: GoogleFonts.orbitron(
                                color: const Color(0xFFF3A522),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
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

  Widget _buildMapFloatingButton({
    required dynamic icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: const Color(0xFF131D24).withValues(alpha: 0.90),
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFF1E3A45),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 4,
            ),
          ],
        ),
        child: Center(
          child: FaIcon(
            icon,
            size: 11,
            color: const Color(0xFF00A4B4),
          ),
        ),
      ),
    );
  }
}
