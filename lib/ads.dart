import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'garage.dart';
import 'rewards.dart';

const _ink = Color(0xFF382E29);
const _gold = Color(0xFFE9AF55);
const _rust = Color(0xFFB95F3B);
const _cream = Color(0xFFF7EBD5);
const _sage = Color(0xFF6F8D73);

/// AdMob ad unit ids. Debug and profile builds use Google's official test
/// units so tapping ads while developing can never get the account flagged;
/// release builds use the real Parcel Stack units.
class AdIds {
  static const _real = kReleaseMode;

  static String get banner => _real
      ? 'ca-app-pub-4732316755316205/1149051124'
      : 'ca-app-pub-3940256099942544/9214589741';

  static String get rewarded => _real
      ? 'ca-app-pub-4732316755316205/4001290228'
      : 'ca-app-pub-3940256099942544/5224354917';

  static String get rewardedInterstitial => _real
      ? 'ca-app-pub-4732316755316205/9804281243'
      : 'ca-app-pub-3940256099942544/5354046379';

  static String get interstitial => _real
      ? 'ca-app-pub-4732316755316205/2270561103'
      : 'ca-app-pub-3940256099942544/1033173712';
}

enum AdOutcome { earned, closedEarly, unavailable }

/// Loads and shows the full-screen ads. Each format keeps one ad preloaded
/// so it can appear instantly, and loads the next one after it is shown.
class Ads {
  Ads._();

  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static InterstitialAd? _interstitial;
  static RewardedAd? _rewarded;
  static RewardedInterstitialAd? _rewardedInterstitial;
  static bool _loadingInterstitial = false;
  static bool _loadingRewarded = false;
  static bool _loadingRewardedInterstitial = false;

  static bool _started = false;

  /// Becomes true once consent allows ads and the SDK is running.
  static final started = ValueNotifier<bool>(false);

  /// Asks for ad consent where the law requires it (EEA, UK, Switzerland and
  /// some US states), then starts the ads SDK only if ads may be requested.
  /// Call after runApp so the consent form has a screen to appear on.
  static Future<void> init() async {
    if (!supported) return;
    // Real ads only from now on: never fall back to the demo countdown,
    // even if the player declines consent.
    RewardedAds.service = AdMobRewardedService();
    // Consent from an earlier session is enough to start right away.
    await _startIfAllowed();
    await _gatherConsent();
    await _startIfAllowed();
  }

  static Future<void> _gatherConsent() {
    final done = Completer<void>();
    void finish([Object? _]) {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(finish),
      finish,
    );
    return done.future;
  }

  static Future<void> _startIfAllowed() async {
    if (_started) return;
    try {
      if (!await ConsentInformation.instance.canRequestAds()) return;
    } catch (_) {
      return;
    }
    _started = true;
    await MobileAds.instance.initialize();
    started.value = true;
    _loadInterstitial();
    _loadRewarded();
    _loadRewardedInterstitial();
  }

  /// Whether Settings must offer a way to change ad consent.
  static Future<bool> privacyOptionsRequired() async {
    if (!supported) return false;
    try {
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  /// Re-opens the consent form so the player can change their choice.
  static Future<void> showPrivacyOptions() async {
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    await _startIfAllowed();
  }

  static void _retryLater(VoidCallback load) =>
      Timer(const Duration(seconds: 30), load);

  static void _loadInterstitial() {
    if (!_started || _interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) {
          _loadingInterstitial = false;
          _retryLater(_loadInterstitial);
        },
      ),
    );
  }

  static void _loadRewarded() {
    if (!_started || _rewarded != null || _loadingRewarded) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewarded = false;
          _rewarded = ad;
        },
        onAdFailedToLoad: (_) {
          _loadingRewarded = false;
          _retryLater(_loadRewarded);
        },
      ),
    );
  }

  static void _loadRewardedInterstitial() {
    if (!_started ||
        _rewardedInterstitial != null ||
        _loadingRewardedInterstitial) {
      return;
    }
    _loadingRewardedInterstitial = true;
    RewardedInterstitialAd.load(
      adUnitId: AdIds.rewardedInterstitial,
      request: const AdRequest(),
      rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewardedInterstitial = false;
          _rewardedInterstitial = ad;
        },
        onAdFailedToLoad: (_) {
          _loadingRewardedInterstitial = false;
          _retryLater(_loadRewardedInterstitial);
        },
      ),
    );
  }

  static bool get rewardedReady => _rewarded != null;
  static bool get rewardedInterstitialReady => _rewardedInterstitial != null;

  static Future<T?> _waitFor<T>(
    T? Function() get, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      final value = get();
      if (value != null) return value;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return get();
  }

  /// Shows the interstitial if one is ready; never waits for a load.
  static Future<void> showInterstitial() async {
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!done.isCompleted) done.complete();
      },
    );
    await ad.show();
    await done.future;
    _loadInterstitial();
  }

  /// Shows the rewarded video, waiting a few seconds for one to load.
  /// [onReady] runs just before the ad covers the screen.
  static Future<AdOutcome> showRewarded({VoidCallback? onReady}) async {
    if (!_started) {
      onReady?.call();
      return AdOutcome.unavailable;
    }
    _loadRewarded();
    final ad = _rewarded ?? await _waitFor(() => _rewarded);
    onReady?.call();
    if (ad == null) return AdOutcome.unavailable;
    _rewarded = null;
    var earned = false;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!done.isCompleted) done.complete();
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    await done.future;
    _loadRewarded();
    return earned ? AdOutcome.earned : AdOutcome.closedEarly;
  }

  /// Shows the rewarded interstitial if one is ready; never waits for a load.
  static Future<AdOutcome> showRewardedInterstitial() async {
    final ad = _rewardedInterstitial;
    if (ad == null) {
      _loadRewardedInterstitial();
      return AdOutcome.unavailable;
    }
    _rewardedInterstitial = null;
    var earned = false;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!done.isCompleted) done.complete();
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    await done.future;
    _loadRewardedInterstitial();
    return earned ? AdOutcome.earned : AdOutcome.closedEarly;
  }

  /// Video ad between levels: shown once when the player first reaches
  /// level 3, 5, 7, … (every two levels).
  static Future<void> maybeShowLevelAd(
    SharedPreferences prefs,
    int level,
  ) async {
    if (!supported || level < 3 || level.isEven) return;
    const key = 'ads_level_interstitials';
    final shown = prefs.getStringList(key) ?? const <String>[];
    if (shown.contains('$level')) return;
    if (_interstitial == null) {
      _loadInterstitial();
      return; // Not ready: try again next time this level opens.
    }
    await prefs.setStringList(key, [...shown, '$level']);
    await showInterstitial();
  }
}

/// Real rewarded video behind the home screen's "watch ad" button.
class AdMobRewardedService implements RewardedAdService {
  @override
  Future<bool> show(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var loading = false;
    if (!Ads.rewardedReady) {
      loading = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator(color: _gold)),
        ),
      );
    }
    final outcome = await Ads.showRewarded(
      onReady: () {
        if (loading) {
          loading = false;
          navigator.pop();
        }
      },
    );
    if (outcome == AdOutcome.unavailable) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No video available right now. Try again soon.'),
        ),
      );
    }
    return outcome == AdOutcome.earned;
  }
}

/// Offered when leaving a level through Main Menu: a short intro screen
/// (required by AdMob for rewarded interstitials) the player can skip.
Future<void> offerMainMenuAd(BuildContext context, GarageStore garage) async {
  if (!Ads.rewardedInterstitialReady || garage.adsLeftToday() == 0) return;
  final messenger = ScaffoldMessenger.of(context);
  final watch = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _AdIntroDialog(seconds: 5),
  );
  if (watch != true) return;
  final outcome = await Ads.showRewardedInterstitial();
  if (outcome != AdOutcome.earned) return;
  final earned = await garage.awardRewardedAd();
  if (earned > 0) {
    messenger.showSnackBar(
      SnackBar(content: Text('+$earned Delivery Tokens!')),
    );
  }
}

class _AdIntroDialog extends StatefulWidget {
  const _AdIntroDialog({required this.seconds});
  final int seconds;
  @override
  State<_AdIntroDialog> createState() => _AdIntroDialogState();
}

class _AdIntroDialogState extends State<_AdIntroDialog> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) {
        t.cancel();
        Navigator.pop(context, true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: _cream,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(28),
      side: const BorderSide(color: _gold, width: 3),
    ),
    icon: const Icon(Icons.card_giftcard_rounded, color: _rust, size: 44),
    title: const Text(
      'Bonus tokens!',
      style: TextStyle(color: _ink, fontWeight: FontWeight.w900),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Watch a short video and earn +${GarageStore.adReward} Delivery Tokens.\n'
          'Starting in $_left…',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: 1 - _left / widget.seconds,
            minHeight: 8,
            color: _gold,
            backgroundColor: _ink.withValues(alpha: .1),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('No thanks'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: _sage),
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Watch now'),
      ),
    ],
  );
}

/// Anchored adaptive banner for the bottom of the game screen. Takes no
/// space until an ad has loaded.
class BannerAdBar extends StatefulWidget {
  const BannerAdBar({super.key});
  @override
  State<BannerAdBar> createState() => _BannerAdBarState();
}

class _BannerAdBarState extends State<BannerAdBar> {
  BannerAd? _ad;
  bool _loaded = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    Ads.started.addListener(_maybeLoad);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoad();
  }

  /// Loads once the ads SDK has started (i.e. after consent allows ads).
  void _maybeLoad() {
    if (!mounted || _requested || !Ads.started.value) return;
    _requested = true;
    _load();
  }

  Future<void> _load() async {
    final width = MediaQuery.sizeOf(context).width.truncate();
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null) return;
    final ad = BannerAd(
      adUnitId: AdIds.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) setState(() => _ad = null);
        },
      ),
    );
    setState(() => _ad = ad);
    await ad.load();
  }

  @override
  void dispose() {
    Ads.started.removeListener(_maybeLoad);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
