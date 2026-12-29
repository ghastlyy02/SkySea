class_name AccountManager
extends Node

## Аккаунты Sable Fruits: user://accounts.json + отдельное сохранение
## user://save_<username>.json на каждый аккаунт, пароль — SHA-256 с солью,
## auto-login по последнему активному пользователю, перенос старого user://save.json.

const ACCOUNTS_PATH := "user://accounts.json"
const LEGACY_SAVE_PATH := "user://save.json"

var accounts: Dictionary = {}
var current_username: String = ""
var _crypto: Crypto = Crypto.new()


func _ready() -> void:
	load_accounts()


func load_accounts() -> void:
	accounts = {}
	if not FileAccess.file_exists(ACCOUNTS_PATH):
		return
	var f: FileAccess = FileAccess.open(ACCOUNTS_PATH, FileAccess.READ)
	if f == null:
		return
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var root: Dictionary = parsed as Dictionary
		var users: Variant = root.get("users", root)
		if users is Dictionary:
			accounts = (users as Dictionary).duplicate(true)


func save_accounts() -> void:
	var root: Dictionary = {"version": 1, "last_user": current_username, "users": accounts}
	var f: FileAccess = FileAccess.open(ACCOUNTS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(root, "\t"))
	f.close()


func _hash_password(password: String, salt: String) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((salt + ":" + password).to_utf8_buffer())
	return ctx.finish().hex_encode()


func _new_salt() -> String:
	return _crypto.generate_random_bytes(16).hex_encode()


static func clean_username(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	if s.begins_with("@"):
		s = s.substr(1)
	var out: String = ""
	for i in range(s.length()):
		var ch: String = s.substr(i, 1)
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			out += ch
	return out


func save_path_for(username: String) -> String:
	if username == "":
		return ""
	return "user://save_%s.json" % username


func save_path() -> String:
	return save_path_for(current_username)


func active_nick() -> String:
	var rec: Dictionary = accounts.get(current_username, {}) as Dictionary
	if rec.is_empty():
		return ""
	return String(rec.get("nick", current_username))


func active_username() -> String:
	return current_username


func is_logged_in() -> bool:
	return current_username != "" and accounts.has(current_username)


func _migrate_legacy(username: String) -> void:
	var target: String = save_path_for(username)
	if username == "" or FileAccess.file_exists(target):
		return
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(LEGACY_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var text: String = f.get_as_text()
	f.close()
	var out: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if out == null:
		return
	out.store_string(text)
	out.close()


func register(nick: String, raw_username: String, password: String) -> String:
	load_accounts()
	var uname: String = clean_username(raw_username)
	var nick_clean: String = nick.strip_edges()
	if nick_clean.length() < 2:
		return "Ник должен быть не короче 2 символов"
	if nick_clean.length() > 18:
		return "Ник слишком длинный"
	if uname.length() < 3 or uname.length() > 16:
		return "@юзер: 3–16 символов (a-z, 0-9, _)"
	if accounts.has(uname):
		return "Такой @юзер уже занят"
	if password.length() < 4:
		return "Пароль должен быть не короче 4 символов"
	var salt: String = _new_salt()
	accounts[uname] = {
		"nick": nick_clean,
		"username": uname,
		"salt": salt,
		"hash": _hash_password(password, salt),
		"created_at": Time.get_unix_time_from_system()
	}
	current_username = uname
	_migrate_legacy(uname)
	save_accounts()
	return ""


func login(raw_username: String, password: String) -> String:
	load_accounts()
	var uname: String = clean_username(raw_username)
	if uname == "":
		return "Введите @юзер"
	if not accounts.has(uname):
		return "Аккаунт не найден"
	var rec: Dictionary = accounts.get(uname, {}) as Dictionary
	var salt: String = String(rec.get("salt", ""))
	var expect: String = String(rec.get("hash", ""))
	if _hash_password(password, salt) != expect:
		return "Неверный пароль"
	current_username = uname
	_migrate_legacy(uname)
	save_accounts()
	return ""


func auto_login() -> bool:
	load_accounts()
	if current_username != "" and accounts.has(current_username):
		_migrate_legacy(current_username)
		return true
	# Пробуем последнего пользователя из файла.
	if FileAccess.file_exists(ACCOUNTS_PATH):
		var f: FileAccess = FileAccess.open(ACCOUNTS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var last: String = String((parsed as Dictionary).get("last_user", ""))
				if accounts.has(last):
					current_username = last
					_migrate_legacy(last)
					return true
	current_username = ""
	return false


func logout() -> void:
	current_username = ""
	save_accounts()


func clear_session_only() -> void:
	current_username = ""
	save_accounts()
