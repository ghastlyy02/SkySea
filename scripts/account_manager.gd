class_name AccountManager
extends Node

## Аккаунты Sable Fruits: user://accounts.json + отдельное сохранение
## user://save_<username>.json на каждый аккаунт, пароль — SHA-256 с солью,
## auto-login по последнему активному пользователю, перенос старого user://save.json.
## Атомарная запись .tmp -> rename с flush/close, резервные копии
## user://accounts_backup.json и user://save_<username>.bak.json с автовосстановлением,
## плюс снапшоты в Documents/SableFruits/ (если системная папка доступна).

const ACCOUNTS_PATH := "user://accounts.json"
const ACCOUNTS_BACKUP_PATH := "user://accounts_backup.json"
const LEGACY_SAVE_PATH := "user://save.json"
const SNAPSHOT_DIR_NAME := "SableFruits"

const SNAPSHOT_MIN_INTERVAL_MS := 60000

var accounts: Dictionary = {}
var current_username: String = ""
var _crypto: Crypto = Crypto.new()
var _snapshot_dir_cache: String = ""
var _snapshot_dir_ready: bool = false
var _snapshot_last_ms: Dictionary = {}


func _ready() -> void:
	load_accounts()


func _snapshot_dir() -> String:
	if _snapshot_dir_ready:
		return _snapshot_dir_cache
	_snapshot_dir_ready = true
	var docs: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if docs == "":
		_snapshot_dir_cache = ""
	else:
		_snapshot_dir_cache = docs.path_join(SNAPSHOT_DIR_NAME)
	return _snapshot_dir_cache


func _atomic_write(path: String, text: String, flush: bool = true) -> bool:
	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	if flush:
		f.flush()
	f.close()
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	if DirAccess.rename_absolute(abs_tmp, abs_dst) != OK:
		# Fallback: прямое копирование поверх, если rename не сработал.
		var dst: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if dst == null:
			return false
		dst.store_string(text)
		if flush:
			dst.flush()
		dst.close()
		DirAccess.remove_absolute(abs_tmp)
	return true


func _read_text(path: String) -> String:
	if path == "" or not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text: String = f.get_as_text()
	f.close()
	return text


func _parse_dict(text: String) -> Dictionary:
	if text == "":
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _snapshot_write(filename: String, text: String) -> void:
	var dir: String = _snapshot_dir()
	if dir == "":
		return
	# Снапшот в Documents: не чаще одного раза в минуту на файл (первый — сразу),
	# чтобы не дёргать fsync и внешнее хранилище на каждом сохранении.
	var now: int = Time.get_ticks_msec()
	var prev: int = int(_snapshot_last_ms.get(filename, -SNAPSHOT_MIN_INTERVAL_MS * 2))
	if now - prev < SNAPSHOT_MIN_INTERVAL_MS:
		return
	_snapshot_last_ms[filename] = now
	var abs_dir: String = dir
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
	var path: String = dir.path_join(filename)
	_atomic_write(path, text, false)


func _snapshot_read(filename: String) -> String:
	var dir: String = _snapshot_dir()
	if dir == "":
		return ""
	return _read_text(dir.path_join(filename))


func _extract_users(parsed: Dictionary) -> Dictionary:
	var users: Variant = parsed.get("users", parsed)
	if users is Dictionary:
		var u: Dictionary = (users as Dictionary).duplicate(true)
		# Отсекаем служебные ключи, если файл без обёртки users.
		if not parsed.has("users"):
			u.erase("version")
			u.erase("last_user")
		return u
	return {}


func _load_accounts_dict() -> Dictionary:
	var candidates: Array[String] = [
		ACCOUNTS_PATH,
		ACCOUNTS_BACKUP_PATH,
		_snapshot_dir().path_join("accounts.json") if _snapshot_dir() != "" else ""
	]
	for i in range(candidates.size()):
		var p: String = candidates[i]
		if p == "":
			continue
		var parsed: Dictionary = _parse_dict(_read_text(p))
		if parsed.is_empty():
			continue
		var users: Dictionary = _extract_users(parsed)
		if users.is_empty() and i > 0:
			continue
		if i > 0:
			# Восстановились из резервной копии — возвращаем основной файл.
			_save_accounts_internal(users, String(parsed.get("last_user", current_username)))
		return users
	return {}


func load_accounts() -> void:
	accounts = _load_accounts_dict()


func _save_accounts_internal(users: Dictionary, last_user: String) -> void:
	var root: Dictionary = {"version": 1, "last_user": last_user, "users": users}
	var text: String = JSON.stringify(root)
	_atomic_write(ACCOUNTS_PATH, text)
	_atomic_write(ACCOUNTS_BACKUP_PATH, text)
	_snapshot_write("accounts.json", text)


func save_accounts() -> void:
	_save_accounts_internal(accounts, current_username)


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


func backup_path_for(username: String) -> String:
	if username == "":
		return ""
	return "user://save_%s.bak.json" % username


func save_path() -> String:
	return save_path_for(current_username)


## Атомарная запись сохранения + резервная копия + снапшот в Documents.
func write_save_text(username: String, text: String) -> bool:
	if username == "":
		return false
	var path: String = save_path_for(username)
	var ok: bool = _atomic_write(path, text)
	_atomic_write(backup_path_for(username), text, false)
	_snapshot_write("save_%s.json" % username, text)
	return ok


## Чтение сохранения с автовосстановлением из .bak.json или Documents.
func read_save_text(username: String) -> String:
	if username == "":
		return ""
	var snap_name: String = "save_%s.json" % username
	var candidates: Array[String] = [
		save_path_for(username),
		backup_path_for(username),
		_snapshot_dir().path_join(snap_name) if _snapshot_dir() != "" else ""
	]
	for idx in range(candidates.size()):
		var p: String = candidates[idx]
		if p == "":
			continue
		var text: String = _read_text(p)
		if not _parse_dict(text).is_empty():
			if idx > 0:
				# Автовосстановление основной файл сохранения из резервной копии.
				_atomic_write(save_path_for(username), text)
			return text
	return ""


func load_save_dict(username: String) -> Dictionary:
	return _parse_dict(read_save_text(username))


func write_save_dict(username: String, data: Dictionary) -> bool:
	if username == "":
		return false
	return write_save_text(username, JSON.stringify(data))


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
	if username == "" or _parse_dict(_read_text(target)).is_empty() == false:
		return
	var legacy: String = _read_text(LEGACY_SAVE_PATH)
	if _parse_dict(legacy).is_empty():
		return
	write_save_text(username, legacy)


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
	# Пробуем последнего пользователя из основного файла/резервной копии/снапшота.
	var sources: Array[String] = [ACCOUNTS_PATH, ACCOUNTS_BACKUP_PATH, _snapshot_dir().path_join("accounts.json") if _snapshot_dir() != "" else ""]
	for p in sources:
		if p == "":
			continue
		var parsed: Dictionary = _parse_dict(_read_text(p))
		if parsed.is_empty():
			continue
		var last: String = String(parsed.get("last_user", ""))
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
