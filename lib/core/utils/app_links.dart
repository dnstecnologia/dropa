import 'package:flutter/foundation.dart';

/// Resolves canonical public links for the Player web app regardless of whether
/// the caller is running in Studio Web, Admin Web, Player Web, or native mobile.
class AppLinks {
  static const String productionPlayerBaseUrl = String.fromEnvironment(
    'APP_PUBLIC_BASE_URL',
    defaultValue: 'https://dropa.darlan-mab.workers.dev/',
  );

  static Uri resolvePlayerBaseUri({Uri? currentBase, bool isWeb = kIsWeb}) {
    final base = currentBase ?? (isWeb ? Uri.base : null);
    if (isWeb && base != null && (base.scheme == 'http' || base.scheme == 'https')) {
      if (base.host.endsWith('github.io')) {
        final segments = base.pathSegments.where((s) => s.isNotEmpty).toList();
        final repoSegment = segments.isNotEmpty ? segments.first : 'oenigma';
        return Uri.parse('${base.origin}/$repoSegment/');
      }
      var cleanPath = base.path;
      cleanPath = cleanPath.replaceFirst(
        RegExp(r'/(studio|admin|cliente)(/.*)?$|/index\.html$', caseSensitive: false),
        '/',
      );
      if (!cleanPath.endsWith('/')) {
        cleanPath = '$cleanPath/';
      }
      return Uri.parse('${base.origin}$cleanPath');
    }
    return Uri.parse(productionPlayerBaseUrl);
  }

  /// Generates the direct promo URL that opens [eventId] in the Player app's
  /// event details screen so players can inspect, subscribe, and start.
  static String playerEventInviteUrl(
    String eventId, {
    Uri? currentBase,
    bool isWeb = kIsWeb,
  }) {
    final cleanId = eventId.trim();
    final baseUri = resolvePlayerBaseUri(currentBase: currentBase, isWeb: isWeb);
    return baseUri.replace(queryParameters: {'eventId': cleanId}).toString();
  }

  /// Generates the referral invite URL containing `?ref=CODE`.
  static String playerReferralUrl(
    String referralCode, {
    Uri? currentBase,
    bool isWeb = kIsWeb,
  }) {
    final cleanCode = referralCode.trim().toUpperCase();
    final baseUri = resolvePlayerBaseUri(currentBase: currentBase, isWeb: isWeb);
    return baseUri.replace(queryParameters: {'ref': cleanCode}).toString();
  }
}
