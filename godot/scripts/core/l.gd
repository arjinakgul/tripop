class_name L
extends RefCounted
## UI strings. English by default, Turkish when the device language is Turkish.
##
## A static table rather than TranslationServer resources: there are about
## thirty strings, most of them built in static UiKit helpers where `tr()` is not
## available, and a missing key here is caught by test_localization instead of
## silently rendering the key.

const FALLBACK := "en"

const STRINGS: Dictionary = {
	"tagline": {"en": "MATCH • POP • SURVIVE", "tr": "EŞLE • PATLAT • DAYAN"},
	"columns": {"en": "COLUMNS", "tr": "SÜTUN"},
	"colors": {"en": "COLORS", "tr": "RENK"},
	"play": {"en": "PLAY", "tr": "OYNA"},
	"menu_hint": {"en": "Stack three of the same color", "tr": "Üç aynı rengi üst üste getir"},

	"settings": {"en": "SETTINGS", "tr": "AYARLAR"},
	"close": {"en": "CLOSE", "tr": "KAPAT"},
	"sound": {"en": "Sound Effects", "tr": "Ses Efektleri"},
	"haptics": {"en": "Vibration", "tr": "Titreşim"},
	"colorblind": {"en": "Colorblind Mode", "tr": "Renk Körü Modu"},
	"theme": {"en": "Theme", "tr": "Tema"},
	"theme_midnight": {"en": "Night", "tr": "Gece"},
	"theme_dark": {"en": "Dark", "tr": "Koyu"},
	"theme_light": {"en": "Light", "tr": "Açık"},
	"theme_pastel": {"en": "Pastel", "tr": "Pastel"},
	"privacy_options": {"en": "Ad Privacy Choices", "tr": "Reklam Gizlilik Tercihleri"},

	"paused": {"en": "PAUSED", "tr": "DURAKLATILDI"},
	"resume": {"en": "RESUME", "tr": "DEVAM ET"},
	"main_menu": {"en": "MAIN MENU", "tr": "ANA MENÜ"},

	"score": {"en": "SCORE", "tr": "SKOR"},
	"best": {"en": "BEST", "tr": "EN İYİ"},
	"best_value": {"en": "BEST: %d", "tr": "EN İYİ: %d"},
	"new_record": {"en": "NEW RECORD!", "tr": "YENİ REKOR!"},
	"play_again": {"en": "PLAY AGAIN", "tr": "TEKRAR OYNA"},
	"continue_ad": {"en": "WATCH AD TO CONTINUE", "tr": "REKLAM İZLE, DEVAM ET"},
	"ad_loading": {"en": "LOADING AD...", "tr": "REKLAM YÜKLENİYOR..."},
	"ad_opening": {"en": "OPENING AD...", "tr": "REKLAM AÇILIYOR..."},
	"ad_failed": {"en": "No ad available right now. Try again.",
		"tr": "Şu an reklam yok. Tekrar dene."},
	"continue_note": {"en": "Clears the top of every column. Once per run.",
		"tr": "Her sütunun üstünü temizler. Oyun başına bir kez."},

	"combo": {"en": "COMBO", "tr": "KOMBO"},
	"all_clear": {"en": "ALL CLEAR!", "tr": "TERTEMİZ!"},

	"ftue_move": {"en": "Tap a column to lift its top box,\nthen tap another column to drop it.",
		"tr": "Bir sütuna dokunup üstteki kutuyu al,\nsonra başka bir sütuna dokunup bırak."},
	"ftue_match": {"en": "Stack 3 of the same color to pop them.",
		"tr": "Aynı renkten 3 kutuyu üst üste getir, patlasın."},
	"ftue_bar": {"en": "A new row arrives each time the bar fills.",
		"tr": "Alttaki çubuk her dolduğunda yeni bir satır gelir."},
}

## Language in use. Empty until first read, then resolved from the device.
static var lang := ""

static func t(key: String) -> String:
	if lang == "":
		lang = resolve(OS.get_locale_language())
	var entry: Dictionary = STRINGS.get(key, {})
	if entry.is_empty():
		push_error("L: missing string '%s'" % key)
		return key
	return entry.get(lang, entry[FALLBACK])

static func resolve(device_language: String) -> String:
	return "tr" if device_language.to_lower().begins_with("tr") else FALLBACK
