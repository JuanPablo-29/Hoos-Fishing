extends Node

const SAVE_PATH := "user://save_game.json"
const VERSION := 1

var pending: Dictionary = {}
var last_error := ""


# Check if a saved game exists
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


# Store an error message
func _fail(message: String) -> bool:
	last_error = message
	return false

# Collect player data and write it to a save file
func save_game(player: Player, selected_slot: int, hour: float) -> bool:
	last_error = ""

	# Do not save during a fishing minigame
	if player.is_fishing:
		return _fail("Finish fishing before saving.")

	# Save inventory slots
	var slots: Array = []

	for entry in player.inventory.slots:
		if entry.is_empty():
			slots.append({})
		else:
			slots.append({
				"item": entry["item"].resource_path,
				"quantity": entry["quantity"]
			})

	# Save all owned fishing rods
	var rods: Array = []

	for rod in player.wallet.owned_rods:
		rods.append(rod.resource_path)

	# Get the player's task board
	var board := player.task_board

	# Collect all player and world data
	var data := {
		"version": VERSION,
		"money": player.wallet.balance,
		"owned_rods": rods,
		"tackle": player.tackle.get_save_data(),
		"equipped_rod": player.equipped_rod.resource_path if player.equipped_rod else "",
		"slots": slots,
		"has_backpack": player.inventory.has_backpack,
		"selected_slot": selected_slot,
		"boat_level": player.boat_level,
		"position": [
			player.position.x,
			player.position.y
		],
		"hour": hour,
		"total_caught": player.catch_tracker.total_caught,
		"catches_by_species": player.catch_tracker.catches_by_species,
		"task": {
			"state": board.state,
			"family": board.family,
			"goal": board.goal,
			"progress": board.progress,
			"seconds_left": board.seconds_left,
			"seen_species": board.seen_species,
			"message": board.message
		}
	}

	# Open a temporary save file
	var file := FileAccess.open(
		SAVE_PATH + ".tmp",
		FileAccess.WRITE
	)

	if file == null:
		return _fail("Could not open save file.")

	# Convert the dictionary to JSON
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()

	var result := file.get_error()
	file.close()

	if result != OK:
		return _fail("Could not write save file.")

	# Replace the old save after successfully writing
	if DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH) != OK:
		return _fail("Could not replace save file.")

	return true

# Load a saved item using its resource path
func _item(path: Variant) -> Resource:
	if not path is String:
		return null

	if not path.begins_with("res://"):
		return null

	if not path.ends_with(".tres"):
		return null

	if not ResourceLoader.exists(path):
		return null

	return load(path)


# Validate a saved numeric value
func _number(
	value: Variant,
	low: float,
	high: float,
	whole: bool = true
) -> bool:
	if not (value is int or value is float):
		return false

	return (
		is_finite(float(value))
		and value >= low
		and value <= high
		and (not whole or floor(float(value)) == value)
	)

# Read and validate the saved game
func prepare_load() -> bool:
	pending.clear()
	last_error = ""

	# Open the save file
	var file := FileAccess.open(
		SAVE_PATH,
		FileAccess.READ
	)

	if file == null:
		return _fail("Could not open saved game.")

	# Convert JSON text back into data
	var raw: Variant = JSON.parse_string(file.get_as_text())
	file.close()

	# Validate the save format
	if not raw is Dictionary or raw.get("version") != VERSION:
		return _fail("Invalid or unsupported save file.")

	var data: Dictionary = raw

	# Validate player data
	if not _number(data.get("money"), 0, 9007199254740991):
		return _fail("Invalid money value.")

	if not _number(data.get("boat_level"), 0, 2):
		return _fail("Invalid boat level.")

	if not _number(data.get("selected_slot"), 0, 2):
		return _fail("Invalid hotbar slot.")

	if not _number(data.get("hour"), 0, 24, false):
		return _fail("Invalid time of day.")
	
	# Validate tackle data, allowing older saves without tackle.
	if not data.get("tackle", {}) is Dictionary:
		return _fail("Invalid tackle data.")

	# Validate player position
	var pos: Variant = data.get("position")

	if not pos is Array or pos.size() != 2:
		return _fail("Invalid player position.")

	if not _number(pos[0], -1000000, 1000000, false):
		return _fail("Invalid player position.")

	if not _number(pos[1], -1000000, 1000000, false):
		return _fail("Invalid player position.")

	# Validate inventory
	if not data.get("has_backpack") is bool:
		return _fail("Invalid backpack data.")

	if not data.get("slots") is Array:
		return _fail("Invalid inventory.")

	var expected := PlayerInventory.HOTBAR_SIZE

	if data["has_backpack"]:
		expected += PlayerInventory.BACKPACK_SIZE

	if data["slots"].size() != expected:
		return _fail("Invalid inventory size.")

	# Reconstruct inventory slots
	var slots: Array[Dictionary] = []

	for entry in data["slots"]:
		if not entry is Dictionary:
			return _fail("Invalid inventory slot.")

		if entry.is_empty():
			slots.append({})
			continue

		var item := _item(entry.get("item"))

		if not (item is Fish or item is FishingRod):
			return _fail("Missing or invalid inventory item.")

		var limit := PlayerInventory.MAX_STACK if item is Fish else 1

		if not _number(entry.get("quantity"), 1, limit):
			return _fail("Invalid item quantity.")

		slots.append({
			"item": item,
			"quantity": int(entry["quantity"])
		})

	# Reconstruct owned fishing rods
	var rods: Array[FishingRod] = []

	if not data.get("owned_rods") is Array:
		return _fail("Invalid owned rods.")

	for path in data["owned_rods"]:
		var rod := _item(path) as FishingRod

		if rod == null:
			return _fail("Missing fishing rod.")

		rods.append(rod)

	# Reconstruct the equipped fishing rod
	var equipped := _item(
		data.get("equipped_rod")
	) as FishingRod

	if equipped == null or not (equipped in rods):
		return _fail("Invalid equipped rod.")

	# Validate catch statistics
	if not _number(data.get("total_caught"), 0, 9007199254740991):
		return _fail("Invalid total catch count.")

	if not data.get("catches_by_species") is Dictionary:
		return _fail("Invalid catch statistics.")

	for count in data["catches_by_species"].values():
		if not _number(count, 0, 9007199254740991):
			return _fail("Invalid catch count.")

	# Validate task data
	var task: Variant = data.get("task")

	if not task is Dictionary:
		return _fail("Invalid task data.")

	if not _number(task.get("family"), 0, TaskBoard.POOL.size() - 1):
		return _fail("Invalid task family.")

	if not _number(task.get("state"), 0, 2):
		return _fail("Invalid task state.")

	if not _number(task.get("goal"), 1, 100):
		return _fail("Invalid task goal.")

	if not _number(task.get("progress"), 0, task["goal"]):
		return _fail("Invalid task progress.")

	if not _number(task.get("seconds_left"), 0, 100000, false):
		return _fail("Invalid task timer.")

	if not task.get("seen_species") is Dictionary:
		return _fail("Invalid task species.")

	if not task.get("message") is String:
		return _fail("Invalid task message.")

	# Replace saved paths with actual resources
	data["slots"] = slots
	data["owned_rods"] = rods
	data["equipped_rod"] = equipped

	# Keep the data until the game scene loads
	pending = data

	return true

# Retrieve the loaded data once
func take_pending() -> Dictionary:
	var data := pending

	pending = {}

	return data


# Restore player data from a saved game
func restore_player(player: Player, data: Dictionary) -> void:

	# Restore wallet
	player.wallet.balance = int(data["money"])
	player.wallet.owned_rods.assign(data["owned_rods"])
	
	# Restore previously purchased tackle upgrades.
	player.tackle.load_save_data(data.get("tackle", {}))

	# Restore inventory
	player.inventory.has_backpack = data["has_backpack"]
	player.inventory.slots.assign(data["slots"])

	# Restore rod and boat
	player.equipped_rod = data["equipped_rod"]
	player.boat_level = int(data["boat_level"])

	# Restore position
	player.position = Vector2(
		data["position"][0],
		data["position"][1]
	)

	# Restore catch statistics
	player.catch_tracker.total_caught = int(data["total_caught"])

	player.catch_tracker.catches_by_species = (
		data["catches_by_species"]
	)

	# Restore task board
	var task: Dictionary = data["task"]
	var board := player.task_board

	board.state = int(task["state"]) as TaskBoard.State
	board.family = int(task["family"])
	board.goal = int(task["goal"])
	board.progress = int(task["progress"])
	board.seconds_left = float(task["seconds_left"])
	board.seen_species = task["seen_species"]
	board.message = task["message"]

	# Notify inventory interfaces
	player.inventory.changed.emit()
