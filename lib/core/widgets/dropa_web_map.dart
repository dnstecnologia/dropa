import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart' as latlong2;

import 'package:oenigma/core/utils/app_colors.dart';

/// Visual map styles supported by the cross-platform/Web tile renderer.
enum DropaMapStyle {
  dark,
  street,
  hybrid,
}

/// Geographical circle overlay in meters rendered on [DropaWebMap].
class DropaMapCircle {
  final latlong2.LatLng point;
  final double radiusMeters;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;

  const DropaMapCircle({
    required this.point,
    required this.radiusMeters,
    required this.fillColor,
    required this.strokeColor,
    this.strokeWidth = 1.5,
  });
}

/// Interactive or static marker item rendered on [DropaWebMap].
class DropaMapMarker {
  final String id;
  final latlong2.LatLng point;
  final Widget child;
  final double width;
  final double height;
  final Alignment alignment;
  final void Function(latlong2.LatLng next)? onDragUpdate;

  const DropaMapMarker({
    required this.id,
    required this.point,
    required this.child,
    this.width = 44,
    this.height = 44,
    this.alignment = Alignment.center,
    this.onDragUpdate,
  });
}

/// Reusable FlutterMap-based map widget for Web (and tile fallback) without
/// Google Maps JS API billing dependencies.
class DropaWebMap extends StatelessWidget {
  final MapController? mapController;
  final latlong2.LatLng initialCenter;
  final double initialZoom;
  final DropaMapStyle style;
  final List<DropaMapMarker> markers;
  final List<DropaMapCircle> circles;
  final latlong2.LatLng? userLocation;
  final bool interactive;
  final void Function(latlong2.LatLng point)? onTap;
  final VoidCallback? onMapReady;
  final TileProvider? tileProvider;

  const DropaWebMap({
    super.key,
    this.mapController,
    required this.initialCenter,
    this.initialZoom = 16.0,
    this.style = DropaMapStyle.hybrid,
    this.markers = const [],
    this.circles = const [],
    this.userLocation,
    this.interactive = true,
    this.onTap,
    this.onMapReady,
    this.tileProvider,
  });

  List<Widget> _buildTileLayers() {
    final provider = tileProvider ?? NetworkTileProvider();
    switch (style) {
      case DropaMapStyle.dark:
        return [
          TileLayer(
            urlTemplate:
                'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
            maxNativeZoom: 19,
            maxZoom: 20,
            tileProvider: provider,
          ),
        ];
      case DropaMapStyle.street:
        return [
          TileLayer(
            urlTemplate:
                'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
            maxNativeZoom: 19,
            maxZoom: 20,
            tileProvider: provider,
          ),
        ];
      case DropaMapStyle.hybrid:
        return [
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
            maxNativeZoom: 17,
            maxZoom: 19,
            tileProvider: provider,
          ),
          TileLayer(
            urlTemplate:
                'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
            maxNativeZoom: 17,
            maxZoom: 19,
            tileProvider: provider,
          ),
          TileLayer(
            urlTemplate:
                'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
            maxNativeZoom: 17,
            maxZoom: 19,
            tileProvider: provider,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final circleMarkers = <CircleMarker>[
      for (final c in circles)
        CircleMarker(
          point: c.point,
          radius: c.radiusMeters,
          useRadiusInMeter: true,
          color: c.fillColor,
          borderColor: c.strokeColor,
          borderStrokeWidth: c.strokeWidth,
        ),
      if (userLocation != null)
        CircleMarker(
          point: userLocation!,
          radius: 18,
          useRadiusInMeter: true,
          color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
          borderColor: const Color(0xFF38BDF8).withValues(alpha: 0.55),
          borderStrokeWidth: 1,
        ),
    ];

    final mapMarkers = <Marker>[
      if (userLocation != null)
        Marker(
          point: userLocation!,
          width: 20,
          height: 20,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0EA5E9),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.7),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ),
      for (final m in markers)
        Marker(
          key: ValueKey(m.id),
          point: m.point,
          width: m.width,
          height: m.height,
          alignment: m.alignment,
          child: m.onDragUpdate == null
              ? m.child
              : Builder(
                  builder: (markerCtx) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (details) {
                      final camera = MapCamera.of(markerCtx);
                      final screen = camera.latLngToScreenOffset(m.point);
                      final next =
                          camera.screenOffsetToLatLng(screen + details.delta);
                      m.onDragUpdate!(next);
                    },
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: m.child,
                    ),
                  ),
                ),
        ),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: initialCenter,
            initialZoom: initialZoom,
            minZoom: 2,
            maxZoom: 19,
            backgroundColor: const Color(0xFF0A1215),
            interactionOptions: InteractionOptions(
              flags: interactive
                  ? (InteractiveFlag.all & ~InteractiveFlag.rotate)
                  : InteractiveFlag.none,
            ),
            onTap: interactive && onTap != null
                ? (_, point) => onTap!(point)
                : null,
            onMapReady: onMapReady,
          ),
          children: [
            ..._buildTileLayers(),
            if (circleMarkers.isNotEmpty) CircleLayer(circles: circleMarkers),
            if (mapMarkers.isNotEmpty) MarkerLayer(markers: mapMarkers),
          ],
        ),
        Positioned(
          bottom: 5,
          left: 6,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                style == DropaMapStyle.hybrid
                    ? 'Esri • OpenStreetMap'
                    : 'CARTO • OpenStreetMap',
                style: GoogleFonts.inter(
                  color: Colors.white60,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// High-contrast teardrop / beacon marker for pins on [DropaWebMap].
class DropaTargetPin extends StatelessWidget {
  final Color color;
  final String? badgeText;
  final bool selected;
  final bool dimmed;
  final FaIconData icon;

  const DropaTargetPin({
    super.key,
    required this.color,
    this.badgeText,
    this.selected = false,
    this.dimmed = false,
    this.icon = FontAwesomeIcons.locationCrosshairs,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: dimmed ? 0.58 : 1.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badgeText != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              margin: const EdgeInsets.only(bottom: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1215).withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? color : Colors.white24,
                  width: 1,
                ),
              ),
              child: Text(
                badgeText!,
                style: GoogleFonts.inter(
                  color: selected ? color : Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          Container(
            width: selected ? 34 : 28,
            height: selected ? 34 : 28,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: selected ? 2.5 : 2.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.65),
                  blurRadius: selected ? 12 : 7,
                  spreadRadius: selected ? 1.5 : 0,
                ),
              ],
            ),
            child: Center(
              child: FaIcon(
                icon,
                size: selected ? 13 : 11,
                color: color.computeLuminance() > 0.55
                    ? Colors.black87
                    : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact map style pill for switching Satélite / Escuro / Mapa on Web.
class DropaMapStyleChip extends StatelessWidget {
  final DropaMapStyle currentStyle;
  final VoidCallback onToggle;

  const DropaMapStyleChip({
    super.key,
    required this.currentStyle,
    required this.onToggle,
  });

  String get _label {
    switch (currentStyle) {
      case DropaMapStyle.hybrid:
        return 'Satélite';
      case DropaMapStyle.dark:
        return 'Escuro';
      case DropaMapStyle.street:
        return 'Mapa';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0F191C).withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.verdeVale.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FaIcon(
                FontAwesomeIcons.layerGroup,
                size: 11,
                color: AppColors.verdeVale,
              ),
              const SizedBox(width: 6),
              Text(
                _label,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
