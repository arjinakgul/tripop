extends Node
## AdMob behind the Ads autoload's backend contract (see autoload/ads.gd).
##
## Only ever loaded on a phone, and only when the plugin in addons/admob is
## present. Startup order matters and follows Google's guidance:
##   1. refresh the consent state (UMP), show the consent form if one is required
##   2. initialise the SDK
##   3. preload one rewarded ad and one interstitial, and keep one of each ready
## Nothing here blocks the game: every step is callback-driven and a failure at
## any point simply leaves the game without ads.

signal rewarded_ready_changed()
signal _rewarded_closed()
signal _interstitial_closed()

## Google's public test units — always used in debug builds, so a development
## build can never generate invalid traffic on the real account.
const TEST_REWARDED := {
	"iOS": "ca-app-pub-3940256099942544/1712485313",
	"Android": "ca-app-pub-3940256099942544/5224354917",
}
const TEST_INTERSTITIAL := {
	"iOS": "ca-app-pub-3940256099942544/4411468910",
	"Android": "ca-app-pub-3940256099942544/1033173712",
}
## Production units. A platform with no entry falls back to the test unit.
const LIVE_REWARDED := {
	"iOS": "ca-app-pub-5415621372972301/7535645206",
	"Android": "ca-app-pub-5415621372972301/4199243536",
}
const LIVE_INTERSTITIAL := {
	"iOS": "ca-app-pub-5415621372972301/2033096570",
	"Android": "ca-app-pub-5415621372972301/2170654023",
}

const CONSENT_TIMEOUT := 10.0
const RETRY_FIRST := 15.0
const RETRY_MAX := 240.0

var _started := false
var _initialized := false
var _consent_resolved := false

var _rewarded: RewardedAd = null
var _rewarded_loader: RewardedAdLoader = null
var _rewarded_loading := false
var _rewarded_retry := RETRY_FIRST
var _reward_earned := false

var _interstitial: InterstitialAd = null
var _interstitial_loader: InterstitialAdLoader = null
var _interstitial_loading := false
var _interstitial_retry := RETRY_FIRST

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unit(live: Dictionary, test: Dictionary) -> String:
	var platform := OS.get_name()
	if not OS.is_debug_build() and live.has(platform):
		return live[platform]
	return test.get(platform, test["iOS"])

# =============================================================================
# Startup: consent, then the SDK
# =============================================================================

func start() -> void:
	if _started:
		return
	_started = true
	var info := UserMessagingPlatform.consent_information
	info.update(ConsentRequestParameters.new(),
		func() -> void:
			if _consent_resolved:
				return
			if info.get_is_consent_form_available() \
					and info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
				_consent_resolved = true
				_show_consent_form()
			else:
				_finish_consent(),
		func(_error: FormError) -> void: _finish_consent())
	# If the consent server never answers (offline at launch), carry on: the SDK
	# uses whatever consent state it stored on a previous launch.
	get_tree().create_timer(CONSENT_TIMEOUT, true, false, true).timeout.connect(_finish_consent)

func _show_consent_form() -> void:
	UserMessagingPlatform.load_consent_form(
		func(form: ConsentForm) -> void:
			form.show(func(_error: FormError) -> void: _initialize()),
		func(_error: FormError) -> void: _initialize())

func _finish_consent() -> void:
	if _consent_resolved:
		return
	_consent_resolved = true
	_initialize()

func _initialize() -> void:
	if _initialized:
		return
	_initialized = true
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		_load_rewarded()
		_load_interstitial()
	MobileAds.initialize(listener)

# =============================================================================
# Rewarded
# =============================================================================

func is_rewarded_ready() -> bool:
	return _rewarded != null

func _load_rewarded() -> void:
	if not _initialized or _rewarded_loading or _rewarded != null:
		return
	_rewarded_loading = true
	var callback := RewardedAdLoadCallback.new()
	callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_loading = false
		_rewarded_retry = RETRY_FIRST
		_rewarded = ad
		rewarded_ready_changed.emit()
	callback.on_ad_failed_to_load = func(_error: LoadAdError) -> void:
		_rewarded_loading = false
		_retry_later(_load_rewarded, _rewarded_retry)
		_rewarded_retry = minf(_rewarded_retry * 2.0, RETRY_MAX)
	_rewarded_loader = RewardedAdLoader.new()
	_rewarded_loader.load(_unit(LIVE_REWARDED, TEST_REWARDED), AdRequest.new(), callback)

## Resolves when the ad has closed. True only if the reward was earned.
func show_rewarded() -> bool:
	var ad := _rewarded
	if ad == null:
		return false
	# Taken out of the cache before showing, so it can never be shown twice.
	_rewarded = null
	_reward_earned = false
	rewarded_ready_changed.emit()

	var content := FullScreenContentCallback.new()
	content.on_ad_dismissed_full_screen_content = func() -> void: _rewarded_closed.emit()
	content.on_ad_failed_to_show_full_screen_content = func(_error: AdError) -> void:
		_rewarded_closed.emit()
	ad.full_screen_content_callback = content

	var reward := OnUserEarnedRewardListener.new()
	reward.on_user_earned_reward = func(_item: RewardedItem) -> void: _reward_earned = true
	ad.show(reward)

	await _rewarded_closed
	# The plugin delivers "earned" and "dismissed" as separate deferred calls;
	# give the reward a moment to land if the two arrive out of order.
	await get_tree().process_frame
	await get_tree().process_frame
	ad.destroy()
	_load_rewarded()
	return _reward_earned

# =============================================================================
# Interstitial
# =============================================================================

func is_interstitial_ready() -> bool:
	return _interstitial != null

func _load_interstitial() -> void:
	if not _initialized or _interstitial_loading or _interstitial != null:
		return
	_interstitial_loading = true
	var callback := InterstitialAdLoadCallback.new()
	callback.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_interstitial_loading = false
		_interstitial_retry = RETRY_FIRST
		_interstitial = ad
	callback.on_ad_failed_to_load = func(_error: LoadAdError) -> void:
		_interstitial_loading = false
		_retry_later(_load_interstitial, _interstitial_retry)
		_interstitial_retry = minf(_interstitial_retry * 2.0, RETRY_MAX)
	_interstitial_loader = InterstitialAdLoader.new()
	_interstitial_loader.load(_unit(LIVE_INTERSTITIAL, TEST_INTERSTITIAL), AdRequest.new(),
		callback)

## Resolves when the interstitial has closed (or failed to open).
func show_interstitial() -> void:
	var ad := _interstitial
	if ad == null:
		return
	_interstitial = null
	var content := FullScreenContentCallback.new()
	content.on_ad_dismissed_full_screen_content = func() -> void: _interstitial_closed.emit()
	content.on_ad_failed_to_show_full_screen_content = func(_error: AdError) -> void:
		_interstitial_closed.emit()
	ad.full_screen_content_callback = content
	ad.show()
	await _interstitial_closed
	ad.destroy()
	_load_interstitial()

func _retry_later(loader: Callable, delay: float) -> void:
	get_tree().create_timer(delay, true, false, true).timeout.connect(loader)

# =============================================================================
# Consent entry point (required wherever a consent form applies)
# =============================================================================

func has_privacy_options() -> bool:
	return UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() \
		== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED

func show_privacy_options() -> void:
	UserMessagingPlatform.show_privacy_options_form()
