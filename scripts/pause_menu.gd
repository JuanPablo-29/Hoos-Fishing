extends Control

var player: Player
var hotbar
var cycle: DayNightCycle

var confirm: ConfirmationDialog
var save_confirm: ConfirmationDialog

var quit_after_save := false
var overwrite_warning := false


# Receive references from MainGame
func bind_game(
	value: Player,
	bar: Control,
	day_cycle: DayNightCycle,
	new_playthrough: bool
) -> void:

	player = value
	hotbar = bar
	cycle = day_cycle

	overwrite_warning = (
		new_playthrough and SaveManager.has_save()
	)


func _ready() -> void:
	# Start with the pause menu hidden
	hide()
	
	# Connect buttons
	$Container/ResumeButton.pressed.connect(toggle_pause)

	$Container/SaveButton.pressed.connect(
		func(): _request_save(false)
	)

	$Container/QuitButton.pressed.connect(
		func(): _request_save(true)
	)

	$Container/MainMenuButton.pressed.connect(
		_request_menu
	)

	# Confirmation before returning to the main menu
	confirm = ConfirmationDialog.new()
	confirm.title = "Main Menu"
	confirm.dialog_text = "Return to main menu?\nUnsaved progress will be lost."
	confirm.confirmed.connect(_return_to_menu)
	add_child(confirm)
	_style_dialog(confirm)

	# Confirmation before overwriting an old save
	save_confirm = ConfirmationDialog.new()
	save_confirm.title = "Overwrite Save"
	save_confirm.dialog_text = "Replace the previous\nsaved game?"
	save_confirm.confirmed.connect(_perform_save)
	add_child(save_confirm)
	_style_dialog(save_confirm)


# Handle Save Game and Save & Quit
func _request_save(quit_game: bool) -> void:
	if not visible or not get_tree().paused:
		return
		
	quit_after_save = quit_game

	if player == null or player.is_fishing:
		$Container/Status.text = "Finish fishing first."
		return

	if overwrite_warning:
		save_confirm.popup_centered(Vector2i(200, 100))
	else:
		_perform_save()


# Save the player's current progress
func _perform_save() -> void:
	if SaveManager.save_game(
		player,
		hotbar.selected_slot,
		cycle.time_of_day
	):
		overwrite_warning = false
		$Container/Status.text = "Game saved!"

		# Only quit if saving succeeds
		if quit_after_save:
			get_tree().quit()

	else:
		$Container/Status.text = SaveManager.last_error


# Confirm returning to the main menu
func _request_menu() -> void:
	confirm.popup_centered(Vector2i(200, 100))

# Return to the main menu
func _return_to_menu() -> void:
	get_tree().paused = false

	if get_tree().change_scene_to_file("res://scenes/main_menu.tscn") != OK:
		get_tree().paused = true
		$Container/Status.text = "Could not open menu."


# Pause or resume gameplay
func toggle_pause() -> void:
	get_tree().paused = not get_tree().paused

	visible = get_tree().paused

	$Container/Status.text = ""


# Handle Escape key
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if not confirm.visible and not save_confirm.visible:
			toggle_pause()
			get_viewport().set_input_as_handled()

# Configure confirmation dialog appearance
func _style_dialog(dialog: ConfirmationDialog) -> void:
	dialog.get_label().add_theme_font_size_override("font_size", 10)
	dialog.get_ok_button().add_theme_font_size_override("font_size", 10)
	dialog.get_cancel_button().add_theme_font_size_override("font_size", 10)
