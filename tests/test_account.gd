extends TestCase
## Login (SaveData): every username is its own backend account; a guest plays with the device id.

const TMP := "user://test_account_save.json"


func _with_temp_save(body: Callable) -> void:
	var sd: Node = Engine.get_main_loop().root.get_node("SaveData")
	var old_path: String = sd.save_path
	sd.save_path = TMP
	sd.load_save()
	body.call(sd)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	sd.save_path = old_path
	sd.load_save()


func test_login_switches_to_the_account_and_back() -> void:
	_with_temp_save(func(sd: Node) -> void:
		var guest: String = sd.player_id
		assert_true(not sd.is_logged_in(), "a guest at first")
		assert_eq(guest, sd.guest_id, "the guest plays with the device id")
		sd.add_skins(["gold"])
		assert_true(sd.login("Demo_Player", "demo@example.com"), "logged in")
		assert_eq(sd.player_id, "user-demo_player", "the account id")
		assert_eq(sd.email, "demo@example.com", "receipts go to the account's email")
		assert_true(not sd.has_skin("gold"), "the guest's skins are not the account's")
		sd.load_save()
		assert_true(sd.is_logged_in() and sd.player_id == "user-demo_player", "stays logged in after a restart")
		sd.logout()
		assert_eq(sd.player_id, guest, "back to the guest id")
		assert_eq(sd.email, "", "no email as a guest"))


func test_login_needs_a_username_and_an_email() -> void:
	_with_temp_save(func(sd: Node) -> void:
		assert_true(not sd.login("ab", "demo@example.com"), "username too short")
		assert_true(not sd.login("bad name", "demo@example.com"), "no spaces")
		assert_true(not sd.login("player1", "not-an-email"), "email checked")
		assert_true(not sd.is_logged_in(), "still a guest"))
