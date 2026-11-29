import 'package:flutter_test/flutter_test.dart';
import 'package:oenigma/core/models/enigma_model.dart';

void main() {
  group('EnigmaModel.fromMap', () {
    test('parses Parse Date map for closedAt and distance buckets cleanly', () {
      final model = EnigmaModel.fromMap({
        'objectId': 'en1',
        'title': 'Baú do Mirante',
        'type': 'qrcode',
        'instruction': 'Encontre a placa no mirante.',
        'prize': '50.0',
        'order': 2,
        'status': 'closed',
        'closedAt': {
          '__type': 'Date',
          'iso': '2026-11-28T18:30:00.000Z',
        },
        'hasAr': true,
        'hasMap': true,
        'hasRadar': false,
        'arPrice': 15.0,
        'mapPrice': 4.99,
        'radarPrice': 2.99,
        'approxDistanceMeters': 300,
        'approxDistanceLabel': '~300m',
      });

      expect(model.id, 'en1');
      expect(model.title, 'Baú do Mirante');
      expect(model.prize, 50.0);
      expect(model.order, 2);
      expect(model.status, 'closed');
      expect(model.closedAt, isNotNull);
      expect(model.closedAt!.toUtc().year, 2026);
      expect(model.hasAr, isTrue);
      expect(model.hasMap, isTrue);
      expect(model.hasRadar, isFalse);
      expect(model.approxDistanceMeters, 300);
      expect(model.approxDistanceLabel, '~300m');
    });

    test('copyWith preserves proximity fields when updating status', () {
      final original = EnigmaModel(
        id: 'en2',
        type: 'text',
        instruction: 'Charada',
        code: '',
        approxDistanceMeters: 150,
        approxDistanceLabel: '< 150m',
      );

      final closed = original.copyWith(status: 'closed');
      expect(closed.status, 'closed');
      expect(closed.approxDistanceMeters, 150);
      expect(closed.approxDistanceLabel, '< 150m');
    });
  });
}
