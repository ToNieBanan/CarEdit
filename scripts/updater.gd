class_name CarUpdater
extends RefCounted
## Aktualizacje CarEdit z GitHub Releases (jak w Banane).
## Powiadomienie TYLKO dla stabilnych wersji vX.Y / vX.Y.Z.
## Wersje beta/alpha/rc/prerelease są pomijane.

const GAME_VERSION := "1.0"
const RELEASES_URL := "https://api.github.com/repos/ToNieBanan/CarEdit/releases?per_page=20"

static func is_stable_tag(tag: String) -> bool:
	var t := tag.strip_edges().to_lower()
	if t.begins_with("v"):
		t = t.substr(1)
	# Odrzuć beta/alpha/rc/dev/preview i wszystko z myślnikiem.
	for bad in ["beta", "alpha", "rc", "dev", "preview", "pre", "test", "-"]:
		if t.contains(bad):
			return false
	var parts := t.split(".")
	if parts.size() < 2 or parts.size() > 3:
		return false
	for p in parts:
		if p == "" or not p.is_valid_int():
			return false
		if str(int(p)) != p and not (p.length() > 1 and p.begins_with("0")):
			return false
	return true

static func parse_version(tag: String) -> Array:
	var t := tag.strip_edges().to_lower()
	if t.begins_with("v"):
		t = t.substr(1)
	var out: Array = [0, 0, 0]
	var parts := t.split(".")
	for i in range(mini(parts.size(), 3)):
		out[i] = int(parts[i]) if parts[i].is_valid_int() else 0
	return out

static func is_newer(candidate: String, current: String = GAME_VERSION) -> bool:
	if not is_stable_tag(candidate):
		return false
	var a := parse_version(candidate)
	var b := parse_version(current)
	for i in range(3):
		if int(a[i]) != int(b[i]):
			return int(a[i]) > int(b[i])
	return false

static func pick_latest_stable(releases: Array, current: String = GAME_VERSION) -> Dictionary:
	# Zwraca najnowszy STABILNY release nowszy od current albo {}.
	var best: Dictionary = {}
	var best_ver: Array = parse_version(current)
	for rel in releases:
		if typeof(rel) != TYPE_DICTIONARY:
			continue
		if bool(rel.get("prerelease", false)) or bool(rel.get("draft", false)):
			continue
		var tag := str(rel.get("tag_name", ""))
		if not is_stable_tag(tag):
			continue
		var ver := parse_version(tag)
		var newer := false
		for i in range(3):
			if int(ver[i]) != int(best_ver[i]):
				newer = int(ver[i]) > int(best_ver[i])
				break
		if newer:
			best_ver = ver
			best = rel
	return best

static func download_url(release: Dictionary) -> String:
	# Na telefonie pobieramy APK, na Windows exe; nigdy odwrotnie.
	var wanted := "CarEdit.apk" if OS.has_feature("android") else "CarEdit.exe"
	for asset in release.get("assets", []):
		if typeof(asset) == TYPE_DICTIONARY and str(asset.get("name", "")) == wanted:
			return str(asset.get("browser_download_url", ""))
	return str(release.get("html_url", "https://github.com/ToNieBanan/CarEdit/releases"))

static func self_test() -> bool:
	var ok := true
	ok = ok and is_stable_tag("v2.0")
	ok = ok and is_stable_tag("v1.2.3")
	ok = ok and not is_stable_tag("v2.0-beta")
	ok = ok and not is_stable_tag("beta v2.0")
	ok = ok and not is_stable_tag("v2.0-rc1")
	ok = ok and not is_stable_tag("v2.0-alpha")
	ok = ok and is_newer("v2.0", "1.0")
	ok = ok and is_newer("v1.1", "1.0")
	ok = ok and not is_newer("v1.0", "1.0")
	ok = ok and not is_newer("v0.9", "1.0")
	ok = ok and not is_newer("v9.9-beta", "1.0")
	var releases: Array = [
		{"tag_name": "v3.0-beta", "prerelease": true},
		{"tag_name": "v2.0", "prerelease": false, "html_url": "https://example.invalid/v2"},
		{"tag_name": "v1.5", "prerelease": false},
		{"tag_name": "v4.0-rc1", "prerelease": false},
	]
	var picked := pick_latest_stable(releases, "1.0")
	ok = ok and str(picked.get("tag_name", "")) == "v2.0"
	ok = ok and pick_latest_stable(releases, "2.0").is_empty()
	return ok
