import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _pendingReferralPrefsKey = 'pending_referral_code';

/// Normalizes a referral code into canonical `ENIGMA-XXXXXX` uppercase format,
/// or returns null if empty or invalid.
String? normalizeReferralCode(String? raw) {
  if (raw == null) return null;
  var clean = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
  if (clean.isEmpty) return null;
  if (!clean.startsWith('ENIGMA-')) {
    clean = 'ENIGMA-$clean';
  }
  final suffix = clean.substring('ENIGMA-'.length);
  if (!RegExp(r'^[A-Z0-9]{4,20}$').hasMatch(suffix)) return null;
  return clean;
}

/// Extrai o código de indicação (`?ref=...`, `?referral=...`, `?referralCode=...`,
/// `?invite=...`, rotas `/r/<codigo>` ou fragment).
String? extractDeepLinkReferralCode(Uri uri) {
  String? pickFromParams(Map<String, String> params) {
    for (final key in const [
      'ref',
      'referral',
      'referralCode',
      'invite',
      'convite',
    ]) {
      final norm = normalizeReferralCode(params[key]);
      if (norm != null) return norm;
    }
    return null;
  }

  final direct = pickFromParams(uri.queryParameters);
  if (direct != null) return direct;

  final segments = uri.pathSegments;
  for (int i = 0; i < segments.length - 1; i++) {
    if (segments[i] == 'r' || segments[i] == 'ref') {
      final norm = normalizeReferralCode(segments[i + 1]);
      if (norm != null) return norm;
    }
  }

  if (uri.fragment.isNotEmpty) {
    final fragUri = Uri.tryParse(
      uri.fragment.startsWith('/') ? uri.fragment : '/${uri.fragment}',
    );
    if (fragUri != null) {
      final fragParam = pickFromParams(fragUri.queryParameters);
      if (fragParam != null) return fragParam;
      final fSegments = fragUri.pathSegments;
      for (int i = 0; i < fSegments.length - 1; i++) {
        if (fSegments[i] == 'r' || fSegments[i] == 'ref') {
          final norm = normalizeReferralCode(fSegments[i + 1]);
          if (norm != null) return norm;
        }
      }
    }
  }

  return null;
}

Future<void> persistPendingReferralCode(String? rawCode) async {
  final norm = normalizeReferralCode(rawCode);
  if (norm == null) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingReferralPrefsKey, norm);
  } catch (_) {}
}

Future<String?> readPendingReferralCode() async {
  final fromUri = extractDeepLinkReferralCode(Uri.base);
  if (fromUri != null) return fromUri;
  try {
    final prefs = await SharedPreferences.getInstance();
    return normalizeReferralCode(prefs.getString(_pendingReferralPrefsKey));
  } catch (_) {
    return null;
  }
}

Future<void> clearPendingReferralCode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingReferralPrefsKey);
  } catch (_) {}
}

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

class DeepLinkReferralNotifier extends Notifier<String?> {
  @override
  String? build() {
    final extracted = extractDeepLinkReferralCode(Uri.base);
    if (extracted != null) {
      persistPendingReferralCode(extracted);
    }
    return extracted;
  }

  void setReferralCode(String? code) {
    final norm = normalizeReferralCode(code);
    state = norm;
    if (norm != null) {
      persistPendingReferralCode(norm);
    }
  }

  void clear() {
    state = null;
    clearPendingReferralCode();
  }
}

final deepLinkReferralCodeProvider =
    NotifierProvider<DeepLinkReferralNotifier, String?>(
      DeepLinkReferralNotifier.new,
    );
