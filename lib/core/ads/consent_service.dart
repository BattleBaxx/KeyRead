import 'dart:async';

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_banner.dart';

/// Abstraction over Google's User Messaging Platform (UMP) SDK for testing.
abstract class ConsentClient {
  Future<void> requestConsentInfoUpdate();
  Future<void> loadAndShowConsentFormIfRequired();
  Future<bool> canRequestAds();
  Future<PrivacyOptionsRequirementStatus> getPrivacyOptionsRequirementStatus();
  Future<void> showPrivacyOptionsForm();
}

class _UmpConsentClient implements ConsentClient {
  @override
  Future<void> requestConsentInfoUpdate() {
    final completer = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        if (!completer.isCompleted) completer.complete();
      },
      (FormError error) {
        if (!completer.isCompleted) completer.completeError(error);
      },
    );
    return completer.future;
  }

  @override
  Future<void> loadAndShowConsentFormIfRequired() {
    final completer = Completer<void>();
    ConsentForm.loadAndShowConsentFormIfRequired((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  @override
  Future<bool> canRequestAds() {
    return ConsentInformation.instance.canRequestAds();
  }

  @override
  Future<PrivacyOptionsRequirementStatus> getPrivacyOptionsRequirementStatus() {
    return ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
  }

  @override
  Future<void> showPrivacyOptionsForm() {
    final completer = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }
}

/// Manages Google UMP consent gathering (GDPR / EEA / UK / Switzerland) and
/// notifies ad widgets/services when ads may be requested.
class ConsentService {
  ConsentService({
    ConsentClient? client,
    bool? isSupported,
  })  : _client = client ?? _UmpConsentClient(),
        _isSupported = isSupported ?? AdConfig.isSupported;

  final ConsentClient _client;
  final bool _isSupported;

  final ValueNotifier<bool> canRequestAdsNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> privacyOptionsRequiredNotifier =
      ValueNotifier<bool>(false);

  bool _onCanRequestAdsFired = false;
  bool _disposed = false;

  bool get canRequestAds => canRequestAdsNotifier.value;
  bool get isPrivacyOptionsRequired => privacyOptionsRequiredNotifier.value;

  /// Requests updated consent info, shows a consent form when required, and
  /// invokes [onCanRequestAds] at most once when ads become allowed.
  ///
  /// Returns the resulting [canRequestAds] state. On unsupported platforms
  /// (such as widget tests), returns `false` without touching platform channels.
  Future<bool> gatherConsent({
    Future<void> Function()? onCanRequestAds,
  }) async {
    if (_disposed || !_isSupported) return false;

    try {
      final cachedAllowed = await _client.canRequestAds();
      if (cachedAllowed && !_disposed) {
        canRequestAdsNotifier.value = true;
        await _triggerOnCanRequestAds(onCanRequestAds);
      }
    } catch (error) {
      debugPrint('ConsentService: failed reading cached consent: $error');
    }

    try {
      await _client.requestConsentInfoUpdate();
      await _client.loadAndShowConsentFormIfRequired();
    } catch (error) {
      debugPrint('ConsentService: consent update failed: $error');
    }

    await _refreshStatus(onCanRequestAds: onCanRequestAds);
    return _disposed ? false : canRequestAds;
  }

  /// Opens the UMP privacy options form so users can review or revoke consent.
  Future<void> showPrivacyOptionsForm({
    Future<void> Function()? onCanRequestAds,
  }) async {
    if (_disposed || !_isSupported) return;

    try {
      await _client.showPrivacyOptionsForm();
    } catch (error) {
      debugPrint('ConsentService: privacy options form failed: $error');
    }

    await _refreshStatus(onCanRequestAds: onCanRequestAds);
  }

  Future<void> _refreshStatus({
    Future<void> Function()? onCanRequestAds,
  }) async {
    if (_disposed) return;

    try {
      final allowed = await _client.canRequestAds();
      if (!_disposed) {
        canRequestAdsNotifier.value = allowed;
      }
    } catch (error) {
      debugPrint('ConsentService: failed reading canRequestAds: $error');
    }

    try {
      final status = await _client.getPrivacyOptionsRequirementStatus();
      if (!_disposed) {
        privacyOptionsRequiredNotifier.value =
            status == PrivacyOptionsRequirementStatus.required;
      }
    } catch (error) {
      debugPrint(
        'ConsentService: failed reading privacy options status: $error',
      );
    }

    if (!_disposed && canRequestAds) {
      await _triggerOnCanRequestAds(onCanRequestAds);
    }
  }

  Future<void> _triggerOnCanRequestAds(
    Future<void> Function()? callback,
  ) async {
    if (_onCanRequestAdsFired || callback == null || _disposed) return;
    _onCanRequestAdsFired = true;
    await callback();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    canRequestAdsNotifier.dispose();
    privacyOptionsRequiredNotifier.dispose();
  }
}

final consentServiceProvider = Provider<ConsentService>((ref) {
  final service = ConsentService();
  ref.onDispose(service.dispose);
  return service;
});
