import 'dart:async';
import 'dart:io' show Platform;
import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../game/config/game_config.dart';
import 'storage_service.dart';

/// Rewarded ad state machine:
///   idle -> loading -> ready -> showing -> idle (otomatik preload)
/// Yükleme/gösterim hatası: loading|showing -> idle, bir sonraki çağrıda reload.
///
/// Init iki aşamalı:
///   init()              -> consent flow (UMP + iOS ATT) — async, bloklamaz
///   _postConsentInit()  -> MobileAds.initialize + preload (consent sonrası)
class AdService {
  // Test unit IDs — debug build için. Google'ın resmi test ID'leri.
  static const String _androidRewardedTestUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _iosRewardedTestUnitId =
      'ca-app-pub-3940256099942544/1712485313';

  // Production unit IDs — release build için. Boş bırakılırsa test ID'ye düşer.
  static const String _androidRewardedProdUnitId = ''; // TODO: Android AdMob hazır olunca
  static const String _iosRewardedProdUnitId =
      'ca-app-pub-5415621372972301/7535645206';

  // Interstitial test unit IDs — Google'ın resmi test ID'leri.
  static const String _androidInterstitialTestUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _iosInterstitialTestUnitId =
      'ca-app-pub-3940256099942544/4411468910';

  // Interstitial production unit IDs — boş bırakılırsa test ID'ye düşer.
  static const String _androidInterstitialProdUnitId = ''; // TODO: Android AdMob hazır olunca
  static const String _iosInterstitialProdUnitId =
      'ca-app-pub-5415621372972301/2033096570';

  RewardedAd? _rewardedAd;
  bool _isLoading = false;
  bool _initialized = false;
  bool _consentFlowStarted = false;

  InterstitialAd? _interstitialAd;
  bool _isInterstitialLoading = false;

  StorageService? _storage;

  /// Reklam genel olarak açık mı? Hem build flag'ine hem de easter egg
  /// promosyon kodu ile kalıcı olarak kapatılmış olup olmadığına bakar.
  bool get _adsAllowed =>
      GameConfig.adsEnabled && !(_storage?.adFreeFromCode ?? false);

  bool get isRewardedReady => _adsAllowed && _rewardedAd != null;
  bool get isInterstitialReady => _adsAllowed && _interstitialAd != null;

  String get _rewardedUnitId {
    final useTest = kDebugMode;
    if (Platform.isIOS) {
      if (useTest) return _iosRewardedTestUnitId;
      return _iosRewardedProdUnitId.isNotEmpty
          ? _iosRewardedProdUnitId
          : _iosRewardedTestUnitId;
    }
    if (Platform.isAndroid) {
      if (useTest) return _androidRewardedTestUnitId;
      return _androidRewardedProdUnitId.isNotEmpty
          ? _androidRewardedProdUnitId
          : _androidRewardedTestUnitId;
    }
    return _androidRewardedTestUnitId;
  }

  String get _interstitialUnitId {
    final useTest = kDebugMode;
    if (Platform.isIOS) {
      if (useTest) return _iosInterstitialTestUnitId;
      return _iosInterstitialProdUnitId.isNotEmpty
          ? _iosInterstitialProdUnitId
          : _iosInterstitialTestUnitId;
    }
    if (Platform.isAndroid) {
      if (useTest) return _androidInterstitialTestUnitId;
      return _androidInterstitialProdUnitId.isNotEmpty
          ? _androidInterstitialProdUnitId
          : _androidInterstitialTestUnitId;
    }
    return _androidInterstitialTestUnitId;
  }

  /// İlk aşama: ads izni varsa consent flow başlat.
  /// Promo kodu ile kapatıldıysa consent ve MobileAds tamamen atlanır.
  Future<void> init({StorageService? storage}) async {
    _storage = storage;
    if (!_adsAllowed) return;
    if (_consentFlowStarted) return;
    _consentFlowStarted = true;

    // Consent flow non-blocking — runApp'i bekletmiyoruz.
    unawaited(_runConsentFlow());
  }

  /// UMP consent → iOS ATT prompt → MobileAds.initialize + preload.
  /// Sıralama kritik: GDPR formu önce, ATT sonra. Apple ATT'yi splash gibi
  /// zincir başında yakalarsa kullanıcı "evet" demeden reddediyor; UMP form'undan
  /// sonra cihaz tanımlayıcı izninin context'i kullanıcıya net gözüküyor.
  Future<void> _runConsentFlow() async {
    try {
      await _requestUmpConsent();
    } catch (e) {
      debugPrint('[AdService] UMP consent flow error: $e');
    }

    if (Platform.isIOS) {
      try {
        await _requestAttPermission();
      } catch (e) {
        debugPrint('[AdService] ATT request error: $e');
      }
    }

    await _postConsentInit();
  }

  Future<void> _requestUmpConsent() async {
    final params = ConsentRequestParameters(
      // Debug coğrafya zorlaması — release'de tagForUnderAgeOfConsent dışı kullanılmaz.
      // Avrupa testi için aşağıyı uncomment edip cihazın test device hash'ini ekleyin:
      // consentDebugSettings: ConsentDebugSettings(
      //   debugGeography: DebugGeography.debugGeographyEea,
      //   testIdentifiers: ['YOUR_TEST_DEVICE_HASH'],
      // ),
    );

    final infoCompleter = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () => infoCompleter.complete(),
      (FormError error) {
        debugPrint(
          '[AdService] requestConsentInfoUpdate failed: '
          '${error.errorCode} ${error.message}',
        );
        if (!infoCompleter.isCompleted) infoCompleter.complete();
      },
    );
    await infoCompleter.future;

    final formCompleter = Completer<void>();
    ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
      if (error != null) {
        debugPrint(
          '[AdService] consent form dismissed with error: '
          '${error.errorCode} ${error.message}',
        );
      }
      if (!formCompleter.isCompleted) formCompleter.complete();
    });
    await formCompleter.future;
  }

  Future<void> _requestAttPermission() async {
    final current =
        await AppTrackingTransparency.trackingAuthorizationStatus;
    if (current == TrackingStatus.notDetermined) {
      // Apple gereği prompt'u sadece status notDetermined iken çağırmalıyız.
      await AppTrackingTransparency.requestTrackingAuthorization();
    }
  }

  Future<void> _postConsentInit() async {
    if (!_adsAllowed) return;
    if (_initialized) return;
    try {
      await MobileAds.instance.initialize();
      _initialized = true;
      _preloadRewarded();
      _preloadInterstitial();
    } catch (e) {
      debugPrint('[AdService] MobileAds init failed: $e');
    }
  }

  void _preloadRewarded() {
    if (!_adsAllowed) return;
    if (!_initialized || _isLoading || _rewardedAd != null) return;
    _isLoading = true;
    RewardedAd.load(
      adUnitId: _rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isLoading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('[AdService] rewarded load failed: $error');
          _rewardedAd = null;
          _isLoading = false;
        },
      ),
    );
  }

  /// Reklamı gösterir. Kullanıcı ödülü hak ederse true döner.
  /// Reklam yoksa veya hata olursa false; her durumda otomatik preload tetiklenir.
  Future<bool> showRewardedContinue() async {
    if (!_adsAllowed) return false;
    if (!_initialized) {
      debugPrint('[AdService] showRewarded called before init');
      return false;
    }
    final ad = _rewardedAd;
    if (ad == null) {
      _preloadRewarded();
      return false;
    }

    // Çift gösterimi önlemek icin referansı hemen al ve cache'i temizle.
    _rewardedAd = null;

    final completer = Completer<bool>();
    bool earned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _preloadRewarded();
        if (!completer.isCompleted) completer.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[AdService] failed to show: $error');
        ad.dispose();
        _preloadRewarded();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    ad.show(
      onUserEarnedReward: (_, reward) {
        earned = true;
      },
    );

    return completer.future;
  }

  void _preloadInterstitial() {
    if (!_adsAllowed) return;
    if (!_initialized || _isInterstitialLoading || _interstitialAd != null) {
      return;
    }
    _isInterstitialLoading = true;
    InterstitialAd.load(
      adUnitId: _interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialLoading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('[AdService] interstitial load failed: $error');
          _interstitialAd = null;
          _isInterstitialLoading = false;
        },
      ),
    );
  }

  /// Interstitial reklamı gösterir. Reklam yoksa hemen no-op döner ve arka planda
  /// preload tetikler — caller navigate'e devam etmeli.
  Future<void> showInterstitial() async {
    if (!_adsAllowed) return;
    if (!_initialized) {
      debugPrint('[AdService] showInterstitial called before init');
      return;
    }
    final ad = _interstitialAd;
    if (ad == null) {
      _preloadInterstitial();
      return;
    }

    // Çift gösterimi önlemek için referansı hemen al ve cache'i temizle.
    _interstitialAd = null;

    final completer = Completer<void>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _preloadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[AdService] interstitial failed to show: $error');
        ad.dispose();
        _preloadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
    );

    await ad.show();
    return completer.future;
  }

  void dispose() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }
}
