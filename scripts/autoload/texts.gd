extends Node
## Localized texts from res://data/texts.json ({ "sr": {...}, "en": {...} }). Owner: Developer B.
## Language comes from SaveData.language; missing keys fall back to English, then to the key itself.

const PATH := "res://data/texts.json"
const FALLBACK_LANG := "en"

const LANGUAGES: Array[String] = ["sr", "en"]

## Screens rebuild their labels when this fires.
signal language_changed(lang: String)

var _texts: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_texts = parsed if parsed is Dictionary else {}
	if _texts.is_empty():
		push_warning("Texts: could not load %s" % PATH)


func set_language(lang: String) -> void:
	if not LANGUAGES.has(lang) or lang == SaveData.language:
		return
	SaveData.language = lang
	SaveData.save()
	language_changed.emit(lang)


## Switches to the next language in LANGUAGES (title screen button).
func cycle_language() -> void:
	set_language(LANGUAGES[(LANGUAGES.find(SaveData.language) + 1) % LANGUAGES.size()])


## Text for `key`; `args` fills {name} placeholders, e.g. t("shop_price", { "price": "199" }).
func t(key: String, args: Dictionary = {}) -> String:
	var lang: String = SaveData.language if is_instance_valid(SaveData) else FALLBACK_LANG
	var text: String = _texts.get(lang, {}).get(key, _texts.get(FALLBACK_LANG, {}).get(key, key))
	return text.format(args) if not args.is_empty() else text
