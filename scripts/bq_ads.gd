extends Node
## BQ ADS (owner 22 Dec): REWARDED ads after every mission and every tier (win, fail, anything), in career,
## and while the live match screen is finding your team.
## Uses the Poing Studios AdMob plugin (addons/admob, MIT, Google Mobile Ads SDK) on Android phones.
## Format: REWARDED INTERSTITIAL — Google's format for ads that start on their own at natural breaks; the game
## always shows a 5 s "AD STARTS IN…" card with SKIP first (Google policy), and the player gets the reward
## (extra BQ Coins) only when Google says the ad was watched.
## IDs: live_config "ads" block. Until the owner puts the real AdMob app + ad unit IDs in, GOOGLE TEST IDs are used
## (they show "Test Ad" and earn nothing). Real app ID also goes in project.godot [admob] general/android/app_id.
## No phone / no plugin (desktop, editor, CI): no ad, the game just carries on. Tests set `mock = true`.

signal ad_finished(placement: String, rewarded: bool)

const TEST_REWARDED_INTERSTITIAL := "ca-app-pub-3940256099942544/5354046379"
const SINGLETON := "PoingGodotAdMobRewardedInterstitialAd"

var mock := false              # tests: pretend an ad played and was watched
var mock_watch := true
var shown := 0
var _ready_ad = null           # RewardedInterstitialAd
var _loading := false
var _inited := false
var _last_show_ms := -1000000
var _busy := false

func cfg(key: String, fallback):
	var lc := get_node_or_null("/root/BQLiveConfig")
	if lc == null or not ("data" in lc):
		return fallback
	var a = lc.data.get("ads", {})
	return a.get(key, fallback) if a is Dictionary else fallback

func enabled() -> bool:
	return bool(cfg("enabled", true))

func real_ads() -> bool:
	return OS.has_feature("android") and Engine.has_singleton(SINGLETON)

func _ready() -> void:
	if real_ads() and enabled():
		_init_sdk.call_deferred()

## Consent first (GDPR/UMP), then start the SDK, then keep one ad loaded.
func _init_sdk() -> void:
	var ci: ConsentInformation = UserMessagingPlatform.consent_information
	ci.update(ConsentRequestParameters.new(),
		func() -> void:
			if ci.get_is_consent_form_available() and ci.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
				UserMessagingPlatform.load_consent_form(
					func(form: ConsentForm) -> void: form.show(func(_e) -> void: _start_sdk()),
					func(_e) -> void: _start_sdk())
			else:
				_start_sdk(),
		func(_e) -> void: _start_sdk())

func _start_sdk() -> void:
	if _inited:
		return
	_inited = true
	var done := OnInitializationCompleteListener.new()
	done.on_initialization_complete = func(_s) -> void: preload_ad()
	MobileAds.initialize(done)

func unit_id() -> String:
	var id := String(cfg("android_rewarded_interstitial", ""))
	return id if id.begins_with("ca-app-pub-") else TEST_REWARDED_INTERSTITIAL

func preload_ad() -> void:
	if not real_ads() or _loading or _ready_ad != null:
		return
	_loading = true
	var cb := RewardedInterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad) -> void:
		_loading = false
		_ready_ad = ad
	cb.on_ad_failed_to_load = func(_e) -> void:
		_loading = false
		get_tree().create_timer(30.0).timeout.connect(preload_ad)
	RewardedInterstitialAdLoader.new().load(unit_id(), AdRequest.new(), cb)

func is_ready() -> bool:
	if not enabled():
		return false
	return mock or _ready_ad != null

## Not more than one ad every `cooldown_seconds` (default 60), so back-to-back screens don't stack ads.
func cooled_down() -> bool:
	return Time.get_ticks_msec() - _last_show_ms >= int(cfg("cooldown_seconds", 60)) * 1000

func can_show() -> bool:
	return is_ready() and cooled_down() and not _busy

## Show the ad now. on_done(rewarded: bool) always runs once — also when no ad could play.
func show_rewarded(placement: String, on_done: Callable = Callable()) -> void:
	if not can_show():
		_finish(placement, false, on_done)
		return
	_busy = true
	_last_show_ms = Time.get_ticks_msec()
	shown += 1
	if mock:
		_finish.call_deferred(placement, mock_watch, on_done)
		return
	var ad = _ready_ad
	_ready_ad = null
	var got := [false]
	var fs := FullScreenContentCallback.new()
	fs.on_ad_dismissed_full_screen_content = func() -> void:
		ad.destroy()
		_finish(placement, got[0], on_done)
		preload_ad()
	fs.on_ad_failed_to_show_full_screen_content = func(_e) -> void:
		ad.destroy()
		_finish(placement, false, on_done)
		preload_ad()
	ad.full_screen_content_callback = fs
	var rw := OnUserEarnedRewardListener.new()
	rw.on_user_earned_reward = func(_item) -> void: got[0] = true
	ad.show(rw)

func _finish(placement: String, rewarded: bool, on_done: Callable) -> void:
	_busy = false
	ad_finished.emit(placement, rewarded)
	if on_done.is_valid():
		on_done.call(rewarded)

## Extra BQ Coins for watching (owner money rule: coins buy vehicles + starter guns; credits never come from ads).
func reward_coins(earned_coins: int) -> int:
	return maxi(int(cfg("min_reward_coins", 50)), int(round(earned_coins * float(cfg("reward_coin_mult", 1.0)))))
