class_name UpgradeShopModal
extends ColorRect

signal buy_requested(upgrade_id: String)
signal closed

@onready var credits_label: Label = $Center/Panel/Margin/VBox/CreditsLabel
@onready var btn_lithium: Button = $Center/Panel/Margin/VBox/Rows/LithiumRow/BuyButton
@onready var btn_boots: Button = $Center/Panel/Margin/VBox/Rows/BootsRow/BuyButton
@onready var btn_flares: Button = $Center/Panel/Margin/VBox/Rows/FlaresRow/BuyButton
@onready var btn_radar: Button = $Center/Panel/Margin/VBox/Rows/RadarRow/BuyButton
@onready var close_button: Button = $Center/Panel/Margin/VBox/CloseButton


func _ready() -> void:
	btn_lithium.pressed.connect(func() -> void: buy_requested.emit("lithium_battery"))
	btn_boots.pressed.connect(func() -> void: buy_requested.emit("silent_boots"))
	btn_flares.pressed.connect(func() -> void: buy_requested.emit("flare_pack"))
	btn_radar.pressed.connect(func() -> void: buy_requested.emit("loot_radar"))
	close_button.pressed.connect(close_shop)
	if AudioManager != null:
		AudioManager.connect_ui_buttons(self)


func open_shop(credits: int, upgrades_dict: Dictionary, flares: int) -> void:
	refresh_state(credits, upgrades_dict, flares)
	visible = true
	if close_button != null:
		close_button.call_deferred("grab_focus")


func close_shop() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_shop_open() -> bool:
	return visible


func refresh_state(credits: int, upgrades_dict: Dictionary, flares: int) -> void:
	if credits_label != null:
		credits_label.text = "Kredit Tim: %d" % credits

	var has_lithium := bool(upgrades_dict.get("lithium_battery", false))
	var has_boots := bool(upgrades_dict.get("silent_boots", false))
	var has_radar := bool(upgrades_dict.get("loot_radar", false))

	if btn_lithium != null:
		btn_lithium.text = "TERPASANG" if has_lithium else "Beli (300)"
		btn_lithium.disabled = has_lithium or credits < 300
	if btn_boots != null:
		btn_boots.text = "TERPASANG" if has_boots else "Beli (250)"
		btn_boots.disabled = has_boots or credits < 250
	if btn_flares != null:
		btn_flares.text = "Beli +3 (150) [Stok: %d]" % flares
		btn_flares.disabled = credits < 150
	if btn_radar != null:
		btn_radar.text = "TERPASANG" if has_radar else "Beli (350)"
		btn_radar.disabled = has_radar or credits < 350
