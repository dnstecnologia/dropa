import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as latlong2;
import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/widgets/dropa_web_map.dart';

class _TestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

void main() {
  testWidgets(
      'DropaWebMap renders markers, radius circles, GPS user dot, and responds to taps',
      (tester) async {
    latlong2.LatLng? tappedPoint;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 480,
            child: DropaWebMap(
              initialCenter: const latlong2.LatLng(-6.555568, -49.884743),
              initialZoom: 16.0,
              style: DropaMapStyle.hybrid,
              tileProvider: _TestTileProvider(),
              userLocation: const latlong2.LatLng(-6.5560, -49.8850),
              onTap: (point) => tappedPoint = point,
              circles: [
                DropaMapCircle(
                  point: const latlong2.LatLng(-6.555568, -49.884743),
                  radiusMeters: 300,
                  fillColor: AppColors.amareloVale.withValues(alpha: 0.1),
                  strokeColor: AppColors.amareloVale,
                ),
                DropaMapCircle(
                  point: const latlong2.LatLng(-6.555568, -49.884743),
                  radiusMeters: 150,
                  fillColor: AppColors.verdeVale.withValues(alpha: 0.2),
                  strokeColor: AppColors.verdeVale,
                ),
              ],
              markers: const [
                DropaMapMarker(
                  id: 'pin_1',
                  point: latlong2.LatLng(-6.555568, -49.884743),
                  width: 64,
                  height: 60,
                  child: DropaTargetPin(
                    color: AppColors.amareloVale,
                    badgeText: '#1',
                    selected: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('Esri • OpenStreetMap'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)) + const Offset(80, 60));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(tappedPoint, isNotNull);
    expect(tappedPoint!.latitude, closeTo(-6.555568, 0.01));
    expect(tappedPoint!.longitude, closeTo(-49.884743, 0.01));
  });

  testWidgets('DropaMapStyleChip displays mode label and handles toggle',
      (tester) async {
    DropaMapStyle current = DropaMapStyle.hybrid;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DropaMapStyleChip(
              currentStyle: current,
              onToggle: () {
                setState(() {
                  current = current == DropaMapStyle.hybrid
                      ? DropaMapStyle.street
                      : DropaMapStyle.dark;
                });
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Satélite'), findsOneWidget);
    await tester.tap(find.byType(DropaMapStyleChip));
    await tester.pumpAndSettle();
    expect(find.text('Mapa'), findsOneWidget);
    await tester.tap(find.byType(DropaMapStyleChip));
    await tester.pumpAndSettle();
    expect(find.text('Escuro'), findsOneWidget);
  });
}
