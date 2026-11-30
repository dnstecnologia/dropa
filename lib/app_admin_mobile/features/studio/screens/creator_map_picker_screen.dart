import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as latlong2;
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/dropa_web_map.dart';

/// Seletor visual de coordenadas em mapa para o Studio Creator Mobile.
/// Exibe raio real de validação GPS (150m) e zona de decoy do Radar (300m).
class CreatorMapPickerScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;

  const CreatorMapPickerScreen({
    super.key,
    this.initialLat,
    this.initialLng,
  });

  /// Abre o mapa interativo e retorna a string `'lat, lng'` confirmada.
  static Future<String?> pickCoordinates(
    BuildContext context, {
    String? rawCoords,
  }) async {
    double? lat;
    double? lng;
    if (rawCoords != null && rawCoords.contains(',')) {
      final parts = rawCoords.split(',');
      if (parts.length == 2) {
        lat = double.tryParse(parts[0].trim());
        lng = double.tryParse(parts[1].trim());
      }
    }

    final result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => CreatorMapPickerScreen(
          initialLat: lat,
          initialLng: lng,
        ),
      ),
    );
    if (result == null) return null;
    return '${result.latitude.toStringAsFixed(6)}, ${result.longitude.toStringAsFixed(6)}';
  }

  @override
  State<CreatorMapPickerScreen> createState() => _CreatorMapPickerScreenState();
}

class _CreatorMapPickerScreenState extends State<CreatorMapPickerScreen> {
  static const LatLng _defaultCenter = LatLng(-6.5245, -49.8492);

  GoogleMapController? _mapController;
  final fm.MapController _webMapController = fm.MapController();
  bool _webMapReady = false;
  DropaMapStyle _webMapStyle = DropaMapStyle.hybrid;
  late LatLng _selectedPosition;
  latlong2.LatLng? _currentUserLocation;
  bool _locating = false;

  @override
  void dispose() {
    _mapController?.dispose();
    _webMapController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null) {
      _selectedPosition = LatLng(widget.initialLat!, widget.initialLng!);
    } else {
      _selectedPosition = _defaultCenter;
      _centerOnCurrentGps(silent: true);
    }
  }

  Future<void> _centerOnCurrentGps({bool silent = false}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (!silent && mounted) {
          showStudioSnackBar(context, 'Ative o GPS do aparelho.', isError: true);
        }
        return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (!silent && mounted) {
          showStudioSnackBar(
            context,
            'Permissão de localização necessária.',
            isError: true,
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      final next = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _selectedPosition = next;
        _currentUserLocation = latlong2.LatLng(pos.latitude, pos.longitude);
      });
      if (kIsWeb) {
        if (_webMapReady) {
          _webMapController.move(
            latlong2.LatLng(next.latitude, next.longitude),
            16.5,
          );
        }
      } else {
        await _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(next, 16.5),
        );
      }
    } catch (e) {
      if (!silent && mounted) {
        showStudioSnackBar(context, 'Erro ao ler GPS: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final coordText =
        '${_selectedPosition.latitude.toStringAsFixed(6)}, ${_selectedPosition.longitude.toStringAsFixed(6)}';

    return StudioScaffold(
      body: Column(
        children: [
          const StudioGlassHeader(
            title: 'ALVO NO MAPA',
            badgeLabel: 'RAIO TÁTICO',
            badgeIcon: FontAwesomeIcons.mapLocationDot,
            badgeColor: AppColors.verdeVale,
          ),
          Expanded(
            child: Stack(
              children: [
                if (kIsWeb)
                  DropaWebMap(
                    mapController: _webMapController,
                    initialCenter: latlong2.LatLng(
                      _selectedPosition.latitude,
                      _selectedPosition.longitude,
                    ),
                    initialZoom: 16.2,
                    style: _webMapStyle,
                    userLocation: _currentUserLocation,
                    onMapReady: () {
                      _webMapReady = true;
                      _webMapController.move(
                        latlong2.LatLng(
                          _selectedPosition.latitude,
                          _selectedPosition.longitude,
                        ),
                        16.2,
                      );
                    },
                    onTap: (point) {
                      setState(
                        () => _selectedPosition = LatLng(
                          point.latitude,
                          point.longitude,
                        ),
                      );
                    },
                    circles: [
                      DropaMapCircle(
                        point: latlong2.LatLng(
                          _selectedPosition.latitude,
                          _selectedPosition.longitude,
                        ),
                        radiusMeters: 300,
                        fillColor: AppColors.amareloVale.withValues(alpha: 0.08),
                        strokeColor:
                            AppColors.amareloVale.withValues(alpha: 0.75),
                        strokeWidth: 1.5,
                      ),
                      DropaMapCircle(
                        point: latlong2.LatLng(
                          _selectedPosition.latitude,
                          _selectedPosition.longitude,
                        ),
                        radiusMeters: 150,
                        fillColor: AppColors.verdeVale.withValues(alpha: 0.22),
                        strokeColor: AppColors.verdeVale,
                        strokeWidth: 2,
                      ),
                    ],
                    markers: [
                      DropaMapMarker(
                        id: 'target_pin',
                        point: latlong2.LatLng(
                          _selectedPosition.latitude,
                          _selectedPosition.longitude,
                        ),
                        width: 48,
                        height: 48,
                        onDragUpdate: (next) {
                          setState(
                            () => _selectedPosition = LatLng(
                              next.latitude,
                              next.longitude,
                            ),
                          );
                        },
                        child: const DropaTargetPin(
                          color: AppColors.amareloVale,
                          selected: true,
                        ),
                      ),
                    ],
                  )
                else
                  GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: _selectedPosition,
                      zoom: 16.2,
                    ),
                    mapType: MapType.hybrid,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    onMapCreated: (ctrl) => _mapController = ctrl,
                    onTap: (latLng) {
                      setState(() => _selectedPosition = latLng);
                    },
                    markers: {
                      Marker(
                        markerId: const MarkerId('target_pin'),
                        position: _selectedPosition,
                        draggable: true,
                        onDragEnd: (latLng) {
                          setState(() => _selectedPosition = latLng);
                        },
                      ),
                    },
                    circles: {
                      Circle(
                        circleId: const CircleId('validation_150m'),
                        center: _selectedPosition,
                        radius: 150,
                        fillColor: AppColors.verdeVale.withValues(alpha: 0.22),
                        strokeColor: AppColors.verdeVale,
                        strokeWidth: 2,
                      ),
                      Circle(
                        circleId: const CircleId('decoy_300m'),
                        center: _selectedPosition,
                        radius: 300,
                        fillColor: AppColors.amareloVale.withValues(alpha: 0.08),
                        strokeColor: AppColors.amareloVale.withValues(alpha: 0.75),
                        strokeWidth: 1,
                      ),
                    },
                  ),
                if (kIsWeb)
                  Positioned(
                    top: 66,
                    right: 14,
                    child: DropaMapStyleChip(
                      currentStyle: _webMapStyle,
                      onToggle: () {
                        setState(() {
                          _webMapStyle = switch (_webMapStyle) {
                            DropaMapStyle.hybrid => DropaMapStyle.street,
                            DropaMapStyle.street => DropaMapStyle.dark,
                            DropaMapStyle.dark => DropaMapStyle.hybrid,
                          };
                        });
                      },
                    ),
                  ),
                Positioned(
                  top: 12,
                  left: 14,
                  right: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: EnigmaStudioTokens.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: EnigmaStudioTokens.border),
                    ),
                    child: Text(
                      'Toque no mapa ou arraste o pino para definir o alvo exato.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: FloatingActionButton.small(
                    heroTag: 'center_gps_picker',
                    backgroundColor: EnigmaStudioTokens.surface,
                    foregroundColor: AppColors.verdeVale,
                    onPressed: _locating ? null : () => _centerOnCurrentGps(),
                    child: _locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.verdeVale,
                            ),
                          )
                        : const FaIcon(
                            FontAwesomeIcons.locationCrosshairs,
                            size: 16,
                          ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            decoration: const BoxDecoration(
              color: EnigmaStudioTokens.surface,
              border: Border(
                top: BorderSide(color: EnigmaStudioTokens.border, width: 1.2),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const StudioPill(
                        label: '150m Validação Real',
                        icon: FontAwesomeIcons.bullseye,
                        color: AppColors.verdeVale,
                      ),
                      const SizedBox(width: 8),
                      const StudioPill(
                        label: '300m Zona Radar',
                        icon: FontAwesomeIcons.towerBroadcast,
                        color: AppColors.amareloVale,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: EnigmaStudioTokens.surfaceDeep,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: EnigmaStudioTokens.border),
                    ),
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.locationDot,
                          size: 13,
                          color: AppColors.amareloVale,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            coordText,
                            style: GoogleFonts.orbitron(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  StudioPrimaryButton(
                    label: 'CONFIRMAR COORDENADAS',
                    icon: FontAwesomeIcons.check,
                    backgroundColor: AppColors.verdeVale,
                    foregroundColor: Colors.white,
                    onPressed: () =>
                        Navigator.of(context).pop(_selectedPosition),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
