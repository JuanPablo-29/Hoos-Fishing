class_name GambleUI
extends Window

const CHEST_COUNT: int = 5

# Adjustable reward multipliers and probabilities
const MULTIPLIERS: Array[int] = [0, 1, 2, 3]
const WEIGHTS: Array[int] = [40, 30, 20, 10]

@export var closed_chest_texture: Texture2D
@export var open_chest_texture: Texture2D
@export var empty_chest_texture: Texture2D

var player: Player
var selected_slot: int = -1
var selected_fish: Fish

var gamble_quantity: int = 1
var max_quantity: int = 0
var round_finished: bool = false

var chest_rewards: Array[int] = []
var chest_buttons: Array[Button] = []

var fish_label: Label
var result_label: Label
var quantity_label: Label
var wager_label: Label

var minus_button: Button
var plus_button: Button
var again_button: Button
var close_button: Button


func _ready() -> void:
	close_requested.connect(_close_popup)
	_build_ui()


func setup(value: Player) -> void:
	player = value
	_prepare_round()
	popup_centered(Vector2i(280, 180))


# Create the popup interface
func _build_ui() -> void:
	var background := Panel.new()
	var background_style := StyleBoxFlat.new()
	background_style.bg_color = Color("#793100")
	background_style.border_color = Color("#332119")
	background_style.set_border_width_all(2)

	background.add_theme_stylebox_override("panel", background_style)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Match the shop button styling
	var button_style := StyleBoxFlat.new()
	button_style.bg_color = Color(0.2, 0.13, 0.1, 1.0)
	button_style.set_content_margin_all(3)

	var hover_style := button_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color(0.34, 0.17, 0.08, 1.0)

	var gamble_theme := Theme.new()
	gamble_theme.set_stylebox("normal", "Button", button_style)
	gamble_theme.set_stylebox("hover", "Button", hover_style)
	gamble_theme.set_stylebox("pressed", "Button", hover_style)

	theme = gamble_theme
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 2)
	margin.add_child(layout)
	
	var title_label := Label.new()
	title_label.text = "Treasure Chest Gamble"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 12)
	layout.add_child(title_label)

	# Selected fish information
	fish_label = Label.new()
	fish_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fish_label.add_theme_font_size_override("font_size", 11)
	layout.add_child(fish_label)

	# Quantity selector
	var quantity_row := HBoxContainer.new()
	quantity_row.alignment = BoxContainer.ALIGNMENT_CENTER
	quantity_row.add_theme_constant_override("separation", 6)
	layout.add_child(quantity_row)

	minus_button = Button.new()
	minus_button.text = "-"
	minus_button.custom_minimum_size = Vector2(20, 16)
	minus_button.add_theme_font_size_override("font_size", 11)
	minus_button.pressed.connect(_change_quantity.bind(-1))
	quantity_row.add_child(minus_button)

	quantity_label = Label.new()
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantity_label.custom_minimum_size.x = 60
	quantity_label.add_theme_font_size_override("font_size", 11)
	quantity_row.add_child(quantity_label)

	plus_button = Button.new()
	plus_button.text = "+"
	plus_button.custom_minimum_size = Vector2(20, 16)
	plus_button.add_theme_font_size_override("font_size", 11)
	plus_button.pressed.connect(_change_quantity.bind(1))
	quantity_row.add_child(plus_button)

	# Total wager value
	wager_label = Label.new()
	wager_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wager_label.add_theme_font_size_override("font_size", 10)
	layout.add_child(wager_label)

	# Treasure chest buttons
	var chest_row := HBoxContainer.new()
	chest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	chest_row.add_theme_constant_override("separation", 4)
	layout.add_child(chest_row)

	for i in range(CHEST_COUNT):
		var chest := Button.new()

		chest.custom_minimum_size = Vector2(46, 42)
		chest.add_theme_font_size_override("font_size", 10)
		chest.expand_icon = true
		chest.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chest.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		chest.add_theme_constant_override("icon_max_width", 36)

		chest.pressed.connect(_on_chest_pressed.bind(i))

		chest_row.add_child(chest)
		chest_buttons.append(chest)

	# Gambling result
	result_label = Label.new()
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.add_theme_font_size_override("font_size", 10)
	layout.add_child(result_label)

	# Bottom buttons
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(actions)

	again_button = Button.new()
	again_button.text = "Gamble Again"
	again_button.add_theme_font_size_override("font_size", 10)
	again_button.pressed.connect(_prepare_round)
	actions.add_child(again_button)

	close_button = Button.new()
	close_button.text = "Close"
	close_button.add_theme_font_size_override("font_size", 10)
	close_button.pressed.connect(_close_popup)
	actions.add_child(close_button)


# Get the fish from the currently selected hotbar slot
func _get_selected_fish() -> bool:
	if player == null or player.current_item == null:
		return false

	var index: int = player.current_item.slot

	if index < 0 or index >= player.inventory.slots.size():
		return false

	var entry: Dictionary = player.inventory.slots[index]

	if entry.is_empty() or int(entry.get("quantity", 0)) <= 0:
		return false

	var fish := entry.get("item") as Fish

	if fish == null:
		return false

	selected_slot = index
	selected_fish = fish

	return true


# Reset the popup for a new round
func _prepare_round() -> void:
	round_finished = false
	selected_slot = -1
	selected_fish = null

	gamble_quantity = 1
	max_quantity = 0

	chest_rewards.clear()
	again_button.disabled = true

	for i in range(CHEST_COUNT):
		var chest: Button = chest_buttons[i]

		chest.disabled = true
		chest.icon = closed_chest_texture
		chest.modulate = Color.WHITE
		chest.text = "Chest %d" % (i + 1) if chest.icon == null else ""

	result_label.remove_theme_color_override("font_color")

	if not _get_selected_fish():
		gamble_quantity = 0
		fish_label.text = "No fish selected"
		result_label.text = "Select a fish from your hotbar."
		_refresh_quantity()
		return

	var entry: Dictionary = player.inventory.slots[selected_slot]

	max_quantity = int(entry["quantity"])

	fish_label.text = "%s x%d | $%d each" % [
		selected_fish.fish_name,
		max_quantity,
		selected_fish.sell_value
	]

	_refresh_quantity()

	# Assign hidden rewards to all five chests
	for i in range(CHEST_COUNT):
		chest_rewards.append(_roll_multiplier())
		chest_buttons[i].disabled = false

	result_label.text = "Choose a treasure chest!"


# Increase or decrease the wager quantity
func _change_quantity(amount: int) -> void:
	if round_finished or selected_fish == null:
		return

	gamble_quantity = clampi(
		gamble_quantity + amount,
		1,
		max_quantity
	)

	_refresh_quantity()


func _refresh_quantity() -> void:
	quantity_label.text = "%d / %d" % [
		gamble_quantity,
		max_quantity
	]

	minus_button.disabled = (
		round_finished or selected_fish == null
		or gamble_quantity <= 1
	)

	plus_button.disabled = (
		round_finished or selected_fish == null
		or gamble_quantity >= max_quantity
	)

	if selected_fish != null:
		wager_label.text = "Total wager: $%d" % [
			selected_fish.sell_value * gamble_quantity
		]
	else:
		wager_label.text = "Total wager: $0"


# Randomly select a multiplier using the configured weights
func _roll_multiplier() -> int:
	var total_weight: int = 0

	for weight in WEIGHTS:
		total_weight += weight

	var roll: int = randi_range(1, total_weight)

	for i in range(MULTIPLIERS.size()):
		roll -= WEIGHTS[i]

		if roll <= 0:
			return MULTIPLIERS[i]

	return 0


# Handle the selected treasure chest
func _on_chest_pressed(index: int) -> void:
	if round_finished or selected_fish == null:
		return

	if index < 0 or index >= chest_rewards.size():
		return

	if player.current_item == null or player.current_item.slot != selected_slot:
		_prepare_round()
		return

	if selected_slot < 0 or selected_slot >= player.inventory.slots.size():
		_prepare_round()
		return

	var entry: Dictionary = player.inventory.slots[selected_slot]

	# Validate the fish and available quantity
	if entry.get("item") != selected_fish:
		_prepare_round()
		return

	if gamble_quantity < 1 or int(entry.get("quantity", 0)) < gamble_quantity:
		_prepare_round()
		return

	round_finished = true

	var multiplier: int = chest_rewards[index]
	var wager: int = selected_fish.sell_value * gamble_quantity
	var payout: int = wager * multiplier

	# Remove the wagered fish and award money
	if player.inventory.remove_item(selected_slot, gamble_quantity) != gamble_quantity:
		_prepare_round()
		return

	player.wallet.add_money(payout)

	_reveal_chests(index)

	if multiplier == 0:
		result_label.text = "Empty chest! You lost %d fish." % gamble_quantity
		result_label.add_theme_color_override("font_color", Color.SALMON)
	else:
		result_label.text = "%dx reward! You received $%d." % [
			multiplier,
			payout
		]
		result_label.add_theme_color_override("font_color", Color.LIGHT_GREEN)

	var remaining: int = int(
		player.inventory.slots[selected_slot].get("quantity", 0)
	)

	fish_label.text = "%s remaining: %d" % [
		selected_fish.fish_name,
		remaining
	]

	minus_button.disabled = true
	plus_button.disabled = true
	again_button.disabled = remaining <= 0


# Reveal all five chests after the player makes a choice
func _reveal_chests(chosen_index: int) -> void:
	for i in range(CHEST_COUNT):
		var chest: Button = chest_buttons[i]
		var multiplier: int = chest_rewards[i]

		chest.disabled = true

		if multiplier == 0:
			chest.icon = empty_chest_texture
		else:
			chest.icon = open_chest_texture

		if i == chosen_index:
			chest.text = "%dx Picked" % multiplier
			chest.modulate = Color(1.0, 1.0, 0.6)
		else:
			chest.text = "%dx" % multiplier


func _close_popup() -> void:
	hide()
	queue_free()
