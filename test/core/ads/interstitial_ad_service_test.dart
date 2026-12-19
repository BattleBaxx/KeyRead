import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/ads/ad_banner.dart';
import 'package:keyread/core/ads/interstitial_ad_service.dart';

class _FakeInterstitialAdHandle implements InterstitialAdHandle {
  _FakeInterstitialAdHandle({this.failOnShow = false});

  final bool failOnShow;
  int showCalls = 0;
  int disposeCalls = 0;
  VoidCallback? _onDismissed;
  VoidCallback? _onFailedToShow;

  @override
  Future<void> show({
    required VoidCallback onDismissed,
    required VoidCallback onFailedToShow,
  }) async {
    showCalls++;
    _onDismissed = onDismissed;
    _onFailedToShow = onFailedToShow;
    if (failOnShow) {
      onFailedToShow();
    }
  }

  void dismiss() => _onDismissed?.call();

  void failShow() => _onFailedToShow?.call();

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

void main() {
  group('AdConfig', () {
    test('uses Google test Ad Unit IDs outside release mode', () {
      expect(
        AdConfig.bannerAdUnitId,
        'ca-app-pub-3940256099942544/6300978111',
      );
      expect(
        AdConfig.interstitialAdUnitId,
        'ca-app-pub-3940256099942544/1033173712',
      );
    });
  });

  group('InterstitialAdService', () {
    test(
        'shows interstitial on every 2nd word opened and preloads next after dismiss',
        () async {
      final handles = <_FakeInterstitialAdHandle>[];
      var loadCalls = 0;

      final service = InterstitialAdService(
        isSupported: true,
        loader: (_) async {
          loadCalls++;
          final handle = _FakeInterstitialAdHandle();
          handles.add(handle);
          return handle;
        },
      );
      addTearDown(service.dispose);

      await service.preload();
      expect(loadCalls, 1);
      expect(service.hasLoadedAd, isTrue);

      // First word does not show an ad.
      final firstShown = await service.onWordOpened('receipt');
      expect(firstShown, isFalse);
      expect(handles.first.showCalls, 0);

      // Second word shows the preloaded ad.
      final secondShown = await service.onWordOpened('island');
      expect(secondShown, isTrue);
      expect(handles.first.showCalls, 1);
      expect(service.hasLoadedAd, isFalse);

      // Dismissing triggers preload of the next ad.
      handles.first.dismiss();
      await Future<void>.delayed(Duration.zero);
      expect(loadCalls, 2);
      expect(service.hasLoadedAd, isTrue);
    });

    test('enforces 60-second cooldown before showing another interstitial',
        () async {
      var now = DateTime(2026, 12, 19, 10, 0, 0);
      final handles = <_FakeInterstitialAdHandle>[];

      final service = InterstitialAdService(
        isSupported: true,
        cooldown: const Duration(seconds: 60),
        now: () => now,
        loader: (_) async {
          final handle = _FakeInterstitialAdHandle();
          handles.add(handle);
          return handle;
        },
      );
      addTearDown(service.dispose);

      await service.preload();
      expect(await service.onWordOpened('one'), isFalse);
      expect(await service.onWordOpened('two'), isTrue);
      handles.last.dismiss();
      await Future<void>.delayed(Duration.zero);

      // Two more words within 60 seconds must NOT show an ad.
      now = now.add(const Duration(seconds: 30));
      expect(await service.onWordOpened('three'), isFalse);
      expect(await service.onWordOpened('four'), isFalse);
      expect(handles.last.showCalls, 0);

      // Once 60 seconds have elapsed, the next word triggers the queued ad.
      now = now.add(const Duration(seconds: 30));
      expect(await service.onWordOpened('five'), isTrue);
      expect(handles.last.showCalls, 1);
    });

    test('handles offline / failed load safely and retries when back online',
        () async {
      var online = false;
      var loadCalls = 0;

      final service = InterstitialAdService(
        isSupported: true,
        loader: (_) async {
          loadCalls++;
          if (!online) return null;
          return _FakeInterstitialAdHandle();
        },
      );
      addTearDown(service.dispose);

      await service.preload();
      expect(loadCalls, 1);
      expect(service.hasLoadedAd, isFalse);

      // Opening words offline never throws and returns false.
      expect(await service.onWordOpened('one'), isFalse);
      expect(await service.onWordOpened('two'), isFalse);

      // When back online, preload succeeds and the next open displays the ad.
      online = true;
      await service.preload();
      expect(service.hasLoadedAd, isTrue);
      expect(await service.onWordOpened('three'), isTrue);
    });

    test('is a silent no-op when unsupported', () async {
      var loadCalls = 0;
      final service = InterstitialAdService(
        isSupported: false,
        loader: (_) async {
          loadCalls++;
          return _FakeInterstitialAdHandle();
        },
      );
      addTearDown(service.dispose);

      await service.preload();
      expect(await service.onWordOpened('one'), isFalse);
      expect(await service.onWordOpened('two'), isFalse);
      expect(loadCalls, 0);
      expect(service.hasLoadedAd, isFalse);
    });

    test('clears showing flag and preloads next ad when show fails',
        () async {
      final handles = <_FakeInterstitialAdHandle>[];
      var loadCalls = 0;
      var now = DateTime(2026, 12, 19, 10, 0, 0);

      final service = InterstitialAdService(
        isSupported: true,
        now: () => now,
        loader: (_) async {
          loadCalls++;
          final handle = _FakeInterstitialAdHandle(
            failOnShow: loadCalls == 1,
          );
          handles.add(handle);
          return handle;
        },
      );
      addTearDown(service.dispose);

      await service.preload();
      expect(await service.onWordOpened('one'), isFalse);
      expect(await service.onWordOpened('two'), isTrue);
      await Future<void>.delayed(Duration.zero);

      expect(loadCalls, 2);
      expect(service.hasLoadedAd, isTrue);

      now = now.add(const Duration(seconds: 61));
      expect(await service.onWordOpened('three'), isFalse);
      expect(await service.onWordOpened('four'), isTrue);
      expect(handles.last.showCalls, 1);
    });

    test('dispose releases cached ad and blocks further loads or shows',
        () async {
      final handle = _FakeInterstitialAdHandle();
      var loadCalls = 0;

      final service = InterstitialAdService(
        isSupported: true,
        loader: (_) async {
          loadCalls++;
          return handle;
        },
      );

      await service.preload();
      expect(service.hasLoadedAd, isTrue);

      await service.dispose();
      expect(handle.disposeCalls, 1);
      expect(service.hasLoadedAd, isFalse);

      await service.preload();
      expect(await service.onWordOpened('one'), isFalse);
      expect(await service.onWordOpened('two'), isFalse);
      expect(loadCalls, 1);
      expect(handle.showCalls, 0);
    });

    test('does not load or show when canRequestAds returns false', () async {
      var loadCalls = 0;
      final service = InterstitialAdService(
        isSupported: true,
        canRequestAds: () => false,
        loader: (_) async {
          loadCalls++;
          return _FakeInterstitialAdHandle();
        },
      );
      addTearDown(service.dispose);

      await service.preload();
      expect(await service.onWordOpened('one'), isFalse);
      expect(await service.onWordOpened('two'), isFalse);
      expect(loadCalls, 0);
      expect(service.hasLoadedAd, isFalse);
    });
  });
}
