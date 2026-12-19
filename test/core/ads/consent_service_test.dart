import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:keyread/core/ads/consent_service.dart';

class _FakeConsentClient implements ConsentClient {
  _FakeConsentClient({
    this.cachedCanRequestAds = false,
    this.updatedCanRequestAds = true,
    this.privacyStatus = PrivacyOptionsRequirementStatus.notRequired,
    this.throwOnUpdate = false,
    this.canRequestAdsAfterPrivacyForm,
  });

  final bool cachedCanRequestAds;
  bool updatedCanRequestAds;
  PrivacyOptionsRequirementStatus privacyStatus;
  final bool throwOnUpdate;
  final bool? canRequestAdsAfterPrivacyForm;

  int updateCalls = 0;
  int formIfRequiredCalls = 0;
  int privacyOptionsCalls = 0;
  bool _updated = false;

  @override
  Future<void> requestConsentInfoUpdate() async {
    updateCalls++;
    if (throwOnUpdate) {
      throw StateError('Offline consent error');
    }
    _updated = true;
  }

  @override
  Future<void> loadAndShowConsentFormIfRequired() async {
    formIfRequiredCalls++;
  }

  @override
  Future<bool> canRequestAds() async {
    return _updated ? updatedCanRequestAds : cachedCanRequestAds;
  }

  @override
  Future<PrivacyOptionsRequirementStatus>
      getPrivacyOptionsRequirementStatus() async {
    return privacyStatus;
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    privacyOptionsCalls++;
    if (canRequestAdsAfterPrivacyForm != null) {
      _updated = true;
      updatedCanRequestAds = canRequestAdsAfterPrivacyForm!;
    }
  }
}

void main() {
  group('ConsentService', () {
    test('consent granted updates canRequestAds and fires callback once',
        () async {
      final client = _FakeConsentClient(
        cachedCanRequestAds: true,
        updatedCanRequestAds: true,
      );
      final service = ConsentService(client: client, isSupported: true);
      addTearDown(service.dispose);

      var callbackCount = 0;
      final allowed = await service.gatherConsent(
        onCanRequestAds: () async => callbackCount++,
      );

      expect(allowed, isTrue);
      expect(service.canRequestAds, isTrue);
      expect(callbackCount, 1);
      expect(client.updateCalls, 1);
      expect(client.formIfRequiredCalls, 1);
    });

    test('consent denied leaves canRequestAds false and skips callback',
        () async {
      final client = _FakeConsentClient(
        cachedCanRequestAds: false,
        updatedCanRequestAds: false,
      );
      final service = ConsentService(client: client, isSupported: true);
      addTearDown(service.dispose);

      var callbackCount = 0;
      final allowed = await service.gatherConsent(
        onCanRequestAds: () async => callbackCount++,
      );

      expect(allowed, isFalse);
      expect(service.canRequestAds, isFalse);
      expect(callbackCount, 0);
    });

    test('offline consent update error falls back to cached status safely',
        () async {
      final client = _FakeConsentClient(
        cachedCanRequestAds: true,
        throwOnUpdate: true,
      );
      final service = ConsentService(client: client, isSupported: true);
      addTearDown(service.dispose);

      var callbackCount = 0;
      final allowed = await service.gatherConsent(
        onCanRequestAds: () async => callbackCount++,
      );

      expect(allowed, isTrue);
      expect(service.canRequestAds, isTrue);
      expect(callbackCount, 1);
    });

    test(
        'privacy options required flag updates and form can enable ads later',
        () async {
      final client = _FakeConsentClient(
        cachedCanRequestAds: false,
        updatedCanRequestAds: false,
        privacyStatus: PrivacyOptionsRequirementStatus.required,
        canRequestAdsAfterPrivacyForm: true,
      );
      final service = ConsentService(client: client, isSupported: true);
      addTearDown(service.dispose);

      var callbackCount = 0;
      await service.gatherConsent(
        onCanRequestAds: () async => callbackCount++,
      );
      expect(service.isPrivacyOptionsRequired, isTrue);
      expect(service.canRequestAds, isFalse);
      expect(callbackCount, 0);

      await service.showPrivacyOptionsForm(
        onCanRequestAds: () async => callbackCount++,
      );
      expect(client.privacyOptionsCalls, 1);
      expect(service.canRequestAds, isTrue);
      expect(callbackCount, 1);
    });

    test('is a silent no-op when unsupported', () async {
      final client = _FakeConsentClient(
        cachedCanRequestAds: true,
        updatedCanRequestAds: true,
        privacyStatus: PrivacyOptionsRequirementStatus.required,
      );
      final service = ConsentService(client: client, isSupported: false);
      addTearDown(service.dispose);

      var callbackCount = 0;
      final allowed = await service.gatherConsent(
        onCanRequestAds: () async => callbackCount++,
      );
      await service.showPrivacyOptionsForm(
        onCanRequestAds: () async => callbackCount++,
      );

      expect(allowed, isFalse);
      expect(service.canRequestAds, isFalse);
      expect(service.isPrivacyOptionsRequired, isFalse);
      expect(client.updateCalls, 0);
      expect(client.privacyOptionsCalls, 0);
      expect(callbackCount, 0);
    });
  });
}
