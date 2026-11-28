import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Extrai o ID de um evento a partir de query strings (`?eventId=...` ou `?event=...`),
/// rotas `/e/<id>` ou fragments `#/e/<id>` em deep links web/mobile.
String? extractDeepLinkEventId(Uri uri) {
  final qEventId = uri.queryParameters['eventId'] ?? uri.queryParameters['event'];
  if (qEventId != null && qEventId.trim().isNotEmpty) {
    return qEventId.trim();
  }

  final segments = uri.pathSegments;
  for (int i = 0; i < segments.length - 1; i++) {
    if (segments[i] == 'e' || segments[i] == 'event') {
      final candidate = segments[i + 1].trim();
      if (candidate.isNotEmpty) return candidate;
    }
  }

  if (uri.fragment.isNotEmpty) {
    final fragUri = Uri.tryParse(uri.fragment.startsWith('/') ? uri.fragment : '/${uri.fragment}');
    if (fragUri != null) {
      final fParam = fragUri.queryParameters['eventId'] ?? fragUri.queryParameters['event'];
      if (fParam != null && fParam.trim().isNotEmpty) {
        return fParam.trim();
      }
      final fSegments = fragUri.pathSegments;
      for (int i = 0; i < fSegments.length - 1; i++) {
        if (fSegments[i] == 'e' || fSegments[i] == 'event') {
          final candidate = fSegments[i + 1].trim();
          if (candidate.isNotEmpty) return candidate;
        }
      }
    }
  }

  return null;
}

class DeepLinkEventNotifier extends Notifier<String?> {
  @override
  String? build() => extractDeepLinkEventId(Uri.base);

  void setEventId(String? eventId) {
    state = (eventId != null && eventId.trim().isNotEmpty) ? eventId.trim() : null;
  }

  void clear() {
    state = null;
  }
}

final deepLinkEventIdProvider = NotifierProvider<DeepLinkEventNotifier, String?>(
  DeepLinkEventNotifier.new,
);
