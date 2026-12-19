import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'consent_service.dart';

/// AdMob configuration.
///
/// Release builds (`kReleaseMode`) use KeyRead's production Ad Unit IDs.
/// Debug and profile builds automatically fall back to Google's official test
/// Ad Unit IDs so development runs never risk accidental self-clicks.
/// Never click your own live production ads; AdMob can suspend the account.
abstract final class AdConfig {
  static const String _testBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _prodBannerAdUnitId =
      'ca-app-pub-2473369710951549/6426196440';

  static const String _testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _prodInterstitialAdUnitId =
      'ca-app-pub-2473369710951549/7707167728';

  static const String bannerAdUnitId =
      kReleaseMode ? _prodBannerAdUnitId : _testBannerAdUnitId;
  static const String interstitialAdUnitId =
      kReleaseMode ? _prodInterstitialAdUnitId : _testInterstitialAdUnitId;

  /// Ads only run on real Android/iOS devices (not in widget tests or web).
  static bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void>? _initFuture;

  /// Starts the Google Mobile Ads SDK once. Safe to call multiple times or
  /// without awaiting.
  static Future<void> initialize() {
    if (!isSupported) return Future<void>.value();
    return _initFuture ??= MobileAds.instance.initialize().then((_) {});
  }
}

/// An anchored adaptive Google banner ad. Takes no space until an ad has
/// loaded, stays hidden if loading fails (e.g. offline), waits for UMP consent
/// before requesting ads, and automatically retries with backoff and resume.
class AdBanner extends ConsumerStatefulWidget {
  const AdBanner({super.key, this.safeArea = true});

  final bool safeArea;

  @override
  ConsumerState<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends ConsumerState<AdBanner>
    with WidgetsBindingObserver {
  static const List<Duration> _retryBackoff = [
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
  ];

  ConsentService? _consentService;
  BannerAd? _bannerAd;
  AdSize? _adSize;
  bool _loaded = false;
  bool _isLoading = false;
  int? _lastWidth;
  int _retryAttempt = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    if (AdConfig.isSupported) {
      WidgetsBinding.instance.addObserver(this);
      final consent = ref.read(consentServiceProvider);
      _consentService = consent;
      consent.canRequestAdsNotifier.addListener(_handleConsentChanged);
    }
  }

  void _handleConsentChanged() {
    if (!mounted) return;
    if (!(_consentService?.canRequestAds ?? false)) return;
    final width = _lastWidth;
    if (width != null && width > 0 && !_loaded && !_isLoading) {
      _retryAttempt = 0;
      _loadAdaptiveAd(width);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!AdConfig.isSupported) return;
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0 || width == _lastWidth) return;
    _lastWidth = width;
    if (!(_consentService?.canRequestAds ?? false)) return;
    _retryAttempt = 0;
    _loadAdaptiveAd(width);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_loaded &&
        !_isLoading &&
        (_consentService?.canRequestAds ?? false)) {
      final width = _lastWidth;
      if (width != null && width > 0) {
        _retryAttempt = 0;
        _loadAdaptiveAd(width);
      }
    }
  }

  Future<void> _loadAdaptiveAd(int width) async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _isLoading = true;

    final previous = _bannerAd;
    _bannerAd = null;
    _loaded = false;
    await previous?.dispose();

    final adaptiveSize =
        await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted) {
      _isLoading = false;
      return;
    }

    final size = adaptiveSize ?? AdSize.banner;
    final ad = BannerAd(
      adUnitId: AdConfig.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          _isLoading = false;
          _retryAttempt = 0;
          if (!mounted) {
            loadedAd.dispose();
            return;
          }
          setState(() {
            _bannerAd = loadedAd as BannerAd;
            _adSize = size;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (failedAd, _) {
          failedAd.dispose();
          _isLoading = false;
          if (!mounted) return;
          setState(() {
            _bannerAd = null;
            _loaded = false;
          });
          _scheduleRetry(width);
        },
      ),
    );
    _bannerAd = ad;
    await ad.load();
  }

  void _scheduleRetry(int width) {
    if (_retryAttempt >= _retryBackoff.length) return;
    final delay = _retryBackoff[_retryAttempt++];
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (!mounted || _loaded || _isLoading) return;
      _loadAdaptiveAd(width);
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _consentService?.canRequestAdsNotifier.removeListener(_handleConsentChanged);
    if (AdConfig.isSupported) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _bannerAd;
    final size = _adSize ?? ad?.size;
    if (ad == null || size == null || !_loaded) return const SizedBox.shrink();
    final adContent = Center(
      heightFactor: 1,
      child: SizedBox(
        width: size.width.toDouble(),
        height: size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
    if (!widget.safeArea) return adContent;
    return SafeArea(
      top: false,
      child: adContent,
    );
  }
}
