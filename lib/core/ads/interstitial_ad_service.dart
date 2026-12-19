import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_banner.dart';
import 'consent_service.dart';

/// Abstraction over a loaded interstitial ad for testability.
abstract class InterstitialAdHandle {
  Future<void> show({
    required VoidCallback onDismissed,
    required VoidCallback onFailedToShow,
  });

  Future<void> dispose();
}

/// Loader function returning a preloaded [InterstitialAdHandle] or `null`
/// when loading fails (e.g. offline).
typedef InterstitialAdLoader = Future<InterstitialAdHandle?> Function(
  String adUnitId,
);

class _GoogleInterstitialAdHandle implements InterstitialAdHandle {
  _GoogleInterstitialAdHandle(this._ad);

  final InterstitialAd _ad;

  @override
  Future<void> show({
    required VoidCallback onDismissed,
    required VoidCallback onFailedToShow,
  }) async {
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        unawaited(ad.dispose());
        onDismissed();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        unawaited(ad.dispose());
        onFailedToShow();
      },
    );
    await _ad.show();
  }

  @override
  Future<void> dispose() => _ad.dispose();
}

Future<InterstitialAdHandle?> _loadGoogleInterstitialAd(
  String adUnitId,
) async {
  if (!AdConfig.isSupported) return null;
  final completer = Completer<InterstitialAdHandle?>();
  try {
    await InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (!completer.isCompleted) {
            completer.complete(_GoogleInterstitialAdHandle(ad));
          } else {
            unawaited(ad.dispose());
          }
        },
        onAdFailedToLoad: (_) {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
      ),
    );
  } catch (error) {
    debugPrint('InterstitialAdService: load failed: $error');
    if (!completer.isCompleted) {
      completer.complete(null);
    }
  }
  return completer.future;
}

/// Manages preloading, cooldown throttling, and displaying full-page AdMob
/// interstitial ads on word-breakdown page transitions.
class InterstitialAdService {
  InterstitialAdService({
    this.wordsPerInterstitial = 2,
    this.cooldown = const Duration(seconds: 60),
    InterstitialAdLoader? loader,
    DateTime Function()? now,
    bool? isSupported,
    bool Function()? canRequestAds,
  })  : _loader = loader ?? _loadGoogleInterstitialAd,
        _now = now ?? DateTime.now,
        _isSupported = isSupported ?? AdConfig.isSupported,
        _canRequestAds = canRequestAds ?? _alwaysAllowAds;

  static bool _alwaysAllowAds() => true;

  static const List<Duration> _retryBackoff = [
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
  ];

  final int wordsPerInterstitial;
  final Duration cooldown;
  final InterstitialAdLoader _loader;
  final DateTime Function() _now;
  final bool _isSupported;
  final bool Function() _canRequestAds;

  InterstitialAdHandle? _loadedAd;
  bool _isLoading = false;
  bool _isShowing = false;
  bool _disposed = false;
  int _wordsSinceLastAd = 0;
  DateTime? _lastShownAt;
  int _retryAttempt = 0;
  Timer? _retryTimer;

  bool get hasLoadedAd => _loadedAd != null;

  /// Preloads an interstitial ad if supported and none is already cached or
  /// loading. Never creates timers on unsupported platforms (e.g. widget tests).
  Future<void> preload() async {
    if (_disposed ||
        !_isSupported ||
        !_canRequestAds() ||
        _isLoading ||
        _loadedAd != null) {
      return;
    }
    _retryTimer?.cancel();
    _retryTimer = null;
    _isLoading = true;

    InterstitialAdHandle? handle;
    try {
      handle = await _loader(AdConfig.interstitialAdUnitId);
    } catch (error) {
      debugPrint('InterstitialAdService: preload failed: $error');
      handle = null;
    } finally {
      _isLoading = false;
    }

    if (_disposed) {
      if (handle != null) {
        unawaited(handle.dispose());
      }
      return;
    }

    if (handle != null) {
      _loadedAd = handle;
      _retryAttempt = 0;
    } else {
      _scheduleRetry();
    }
  }

  /// Records a word open and shows a preloaded interstitial if the word count
  /// threshold and cooldown have both been reached.
  ///
  /// Returns `true` if an ad was shown, `false` otherwise.
  Future<bool> onWordOpened(String word) async {
    if (_disposed || !_isSupported || !_canRequestAds() || word.trim().isEmpty) {
      return false;
    }

    if (_wordsSinceLastAd < wordsPerInterstitial) {
      _wordsSinceLastAd++;
    }

    if (_wordsSinceLastAd < wordsPerInterstitial) {
      if (_loadedAd == null && _retryTimer == null && !_isLoading) {
        unawaited(preload());
      }
      return false;
    }

    final last = _lastShownAt;
    final inCooldown = last != null && _now().difference(last) < cooldown;
    if (inCooldown) {
      if (_loadedAd == null && _retryTimer == null && !_isLoading) {
        unawaited(preload());
      }
      return false;
    }

    if (_isShowing || _loadedAd == null) {
      if (_retryTimer == null && !_isLoading) {
        _retryAttempt = 0;
        unawaited(preload());
      }
      return false;
    }

    final ad = _loadedAd!;
    _loadedAd = null;
    _isShowing = true;
    _wordsSinceLastAd = 0;
    _lastShownAt = _now();

    try {
      await ad.show(
        onDismissed: _handleAdClosed,
        onFailedToShow: _handleAdClosed,
      );
      return true;
    } catch (error) {
      debugPrint('InterstitialAdService: show failed: $error');
      _handleAdClosed();
      unawaited(ad.dispose());
      return false;
    }
  }

  void _handleAdClosed() {
    _isShowing = false;
    _retryAttempt = 0;
    if (!_disposed) {
      unawaited(preload());
    }
  }

  void _scheduleRetry() {
    if (_disposed || !_isSupported || _retryAttempt >= _retryBackoff.length) {
      return;
    }
    final delay = _retryBackoff[_retryAttempt++];
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      if (_disposed || _loadedAd != null || _isLoading) return;
      unawaited(preload());
    });
  }

  /// Cancels pending retries and disposes any cached ad handle.
  Future<void> dispose() async {
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    final ad = _loadedAd;
    _loadedAd = null;
    if (ad != null) {
      await ad.dispose();
    }
  }
}

final interstitialAdServiceProvider = Provider<InterstitialAdService>((ref) {
  final service = InterstitialAdService(
    canRequestAds: () => ref.read(consentServiceProvider).canRequestAds,
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
