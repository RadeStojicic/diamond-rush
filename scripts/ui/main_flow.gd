extends Node
## Root of the game (main.tscn). Owner: Developer B.
## TEMPORARY (B3): a hero preview drawn through the Skins API (the same way Developer A does) and a
## Shop button. B4 replaces this with the real flow: title -> intro -> rooms -> ending -> credits.

const SHOP_SCENE: PackedScene = preload("res://scenes/ui/shop.tscn")

@onready var _overlays: CanvasLayer = $Overlays
@onready var _hero: AnimatedSprite2D = $Preview/Hero
@onready var _shop_button: Button = $Overlays/ShopButton

var _shop: Control


func _ready() -> void:
	_shop_button.text = Texts.t("shop_title")
	_shop_button.pressed.connect(open_shop)
	Skins.skin_changed.connect(func(_id: String) -> void: _apply_skin())
	get_viewport().size_changed.connect(_center_hero)
	_apply_skin()
	_center_hero()


func open_shop() -> void:
	if _shop != null:
		return
	_shop = SHOP_SCENE.instantiate()
	_shop.closed.connect(close_shop)
	_overlays.add_child(_shop)
	_shop_button.hide()


func close_shop() -> void:
	if _shop != null:
		_shop.queue_free()
		_shop = null
	_shop_button.show()


func _apply_skin() -> void:
	_hero.sprite_frames = Skins.get_hero_frames()
	_hero.material = Skins.get_hero_material()
	_hero.play(&"idle")


func _center_hero() -> void:
	_hero.position = get_viewport().get_visible_rect().size / 2
