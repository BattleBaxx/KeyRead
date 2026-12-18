import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

/// AdMob configuration.
///
/// The IDs below are Google's official TEST IDs. They always serve sample ads
/// and are safe to click while developing. Before publishing, replace them
/// with your own from https://admob.google.com:
///   1. [bannerAdUnitId] here, and
///   2. the APPLICATION_ID <meta-data> in android/app/src/main/AndroidManifest.xml.
/// Never click your own real ads; AdMob can suspend the account for it.
abstract final class AdConfig {
  static const String bannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';

  /// Ads only run on real Android/iOS devices (not in widget tests or web).
  static bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Starts the Google Mobile Ads SDK. Safe to call without awaiting.
  static Future<void> initialize() async {
    if (!isSupported) return;
    await MobileAds.instance.initialize();
  }
}

/// A standard 320x50 Google banner ad. Takes no space until an ad has loaded,
/// and stays hidden if loading fails (e.g. the phone is offline), so the
/// offline app keeps working exactly as before without a connection.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _bannerAd;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (!AdConfig.isSupported) return;
    _bannerAd = BannerAd(
      adUnitId: AdConfig.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _bannerAd = null;
          if (mounted) setState(() => _loaded = false);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _bannerAd;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}
