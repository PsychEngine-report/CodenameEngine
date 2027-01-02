package funkin.online;

#if ONLINE_ENABLED

import haxe.Http;
import haxe.Json;
import haxe.io.Path;
import lime.system.System;
import lime.system.Clipboard;
import sys.FileSystem;
import sys.io.File;
import funkin.backend.system.Logs;
import funkin.online.schema.RoomState;

using StringTools;

class OnlineAuth {
	public static var accountID:Int = 0;
	public static var accountName:String = "";
	public static var displayName:String = "";
	public static var role:String = "";
	public static var roleColor:String = "";
	public static var club:String = "";
	public static var profileHue:Float = 250;
	public static var profileHue2:Null<Float> = null;
	public static var token:String = null;
	public static var loggedIn:Bool = false;
	private static var loaded:Bool = false;
	private static var savePath:String = null;
	private static var userDirectory:Map<String, Int> = new Map();
	private static var userDirectoryDisplayName:Map<String, String> = new Map();
	private static var userDirectoryRole:Map<Int, String> = new Map();
	private static var userDirectoryRoleColor:Map<Int, String> = new Map();
	private static var userDirectoryClub:Map<Int, String> = new Map();
	private static var userDirectoryProfileHue:Map<Int, Float> = new Map();
	private static var userDirectoryProfileHue2:Map<Int, Float> = new Map();
	private static var userDirectoryHasAvatar:Map<Int, Bool> = new Map();
	private static var userDetailsLoaded:Map<Int, Bool> = new Map();
	private static var userDetailsLoading:Map<Int, Bool> = new Map();
	private static var userDirectoryLoaded:Bool = false;
	private static var userDirectoryLoading:Bool = false;
	private static var userDirectoryCallbacks:Array<Void->Void> = [];

	public static function getSavePath():String {
		if (savePath == null)
			savePath = System.applicationStorageDirectory + "codename_online_auth.json";
		return savePath;
	}

	public static function load():Void {
		if (loaded) return;
		loaded = true;
		try {
			var path = getSavePath();
			if (FileSystem.exists(path)) {
				var data:Dynamic = Json.parse(File.getContent(path));
				if (data != null) {
					var savedServer:String = data.server != null ? Std.string(data.server) : null;
					if (savedServer != null && savedServer != "" && savedServer != OnlineClient.getDefaultServer()) {
						try { FileSystem.deleteFile(path); } catch (_:Dynamic) {}
					} else {
						accountID = data.id != null ? Std.int(data.id) : 0;
						accountName = data.name != null ? Std.string(data.name) : "";
						displayName = data.displayName != null ? Std.string(data.displayName) : accountName;
						role = data.role != null ? Std.string(data.role) : "";
						roleColor = data.roleColor != null ? Std.string(data.roleColor) : "";
						club = data.club != null ? Std.string(data.club) : "";
						profileHue = parseHue(data.profileHue, 250);
						profileHue2 = parseNullableHue(data.profileHue2);
						token = data.token != null ? Std.string(data.token) : null;
					}
				}
			}
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to load codename_online_auth.json: ' + Std.string(e));
		}
		loggedIn = token != null && token != "";
		if (loggedIn) cacheLocalAccount();
		if (loggedIn && isSupported()) syncNickname();
	}

	static function cacheLocalAccount():Void {
		if (accountID <= 0) return;
		userDirectoryRole.set(accountID, role == null ? "" : role);
		if (roleColor != null && roleColor != "") userDirectoryRoleColor.set(accountID, roleColor);
		else userDirectoryRoleColor.remove(accountID);
		if (club != null && club != "") userDirectoryClub.set(accountID, club);
		else userDirectoryClub.remove(accountID);
		userDirectoryProfileHue.set(accountID, profileHue);
		if (profileHue2 != null) userDirectoryProfileHue2.set(accountID, profileHue2);
		else userDirectoryProfileHue2.remove(accountID);
		userDetailsLoaded.set(accountID, true);
	}

	public static function syncNickname():Void {
		if (!isSupported() || !loggedIn || accountName == null || accountName == "") return;
		if (funkin.options.Options.onlineNickname != accountName) {
			funkin.options.Options.onlineNickname = accountName;
			funkin.options.Options.save();
		}
	}


	public static function loadUserDirectory(?callback:Void->Void, force:Bool = false):Void {
		if (!isSupported()) {
			if (callback != null) callback();
			return;
		}
		if (force && !userDirectoryLoading) userDirectoryLoaded = false;
		if (userDirectoryLoaded) {
			if (callback != null) callback();
			return;
		}
		if (callback != null) userDirectoryCallbacks.push(callback);
		if (userDirectoryLoading) return;
		userDirectoryLoading = true;
		var addr:String = OnlineClient.getDefaultServer();
		sys.thread.Thread.create(function() {
			var list:Array<Dynamic> = null;
			try {
				var http = new Http(OnlineClient.addressToUrl(addr) + "/api/list");
				http.setHeader("Accept", "application/json");
				http.onData = function(d:String) {
					if (d == null || d.trim() == "") return;
					try {
						var parsed:Dynamic = Json.parse(d);
						if (Std.isOfType(parsed, Array)) list = cast parsed;
					} catch (_:Dynamic) {}
				};
				http.onError = function(_:String) {};
				http.request(false);
			} catch (_:Dynamic) {}
			var out:Array<Dynamic> = list;
			OnlineClient.runOnMain(function() {
				userDirectoryLoading = false;
				if (out != null) {
					userDirectoryLoaded = true;
					userDirectory.clear();
					userDirectoryDisplayName.clear();
					userDirectoryRole.clear();
					userDirectoryRoleColor.clear();
					userDirectoryProfileHue.clear();
					userDirectoryProfileHue2.clear();
					userDirectoryHasAvatar.clear();
					for (u in out) {
						if (u == null) continue;
						var id:Int = u.id != null ? Std.int(u.id) : 0;
						if (id <= 0) continue;
						var rawName:String = u.name != null ? Std.string(u.name) : "";
						var disp:String = u.displayName != null ? Std.string(u.displayName) : rawName;
						if (rawName != "") {
							userDirectory.set(rawName, id);
							userDirectoryDisplayName.set(rawName, disp);
						}
						if (disp != "") {
							userDirectory.set(disp, id);
							userDirectoryDisplayName.set(disp, disp);
						}
						userDirectoryHasAvatar.set(id, u.hasAvatar == true);
						if (u.role != null) userDirectoryRole.set(id, Std.string(u.role));
						if (u.roleColor != null && Std.string(u.roleColor) != "") userDirectoryRoleColor.set(id, Std.string(u.roleColor));
						userDirectoryProfileHue.set(id, parseHue(u.profileHue, 250));
						var profileHue2Value:Null<Float> = parseNullableHue(u.profileHue2);
						if (profileHue2Value != null) userDirectoryProfileHue2.set(id, profileHue2Value);
					}
					if (isLoggedIn()) cacheLocalAccount();
					for (u in out) {
						if (u == null) continue;
						var id:Int = u.id != null ? Std.int(u.id) : 0;
						var rawName:String = u.name != null ? Std.string(u.name) : "";
						var disp:String = u.displayName != null ? Std.string(u.displayName) : rawName;
						if (id > 0 && rawName.length > 14) {
							var alias:String = rawName.substr(0, 14);
							if (!userDirectory.exists(alias) && !userDirectoryDisplayName.exists(alias)) {
								userDirectory.set(alias, id);
								userDirectoryDisplayName.set(alias, disp);
							}
						}
					}
				}
				var cbs:Array<Void->Void> = userDirectoryCallbacks;
				userDirectoryCallbacks = [];
				for (cb in cbs) cb();
				ChatBox.refreshNames();
			});
		});
	}

	static function parseHue(value:Dynamic, fallback:Float):Float {
		if (value == null) return fallback;
		var parsed:Null<Float> = Std.parseFloat(Std.string(value));
		return parsed == null || Math.isNaN(parsed) ? fallback : parsed;
	}

	static function parseNullableHue(value:Dynamic):Null<Float> {
		if (value == null) return null;
		var raw:String = StringTools.trim(Std.string(value));
		if (raw == "") return null;
		var parsed:Null<Float> = Std.parseFloat(raw);
		return parsed == null || Math.isNaN(parsed) ? null : parsed;
	}

	static function parseIDFromName(name:String):Int {
		if (name == null) return 0;
		var hashIndex:Int = name.lastIndexOf("#");
		if (hashIndex <= 0 || hashIndex >= name.length - 1) return 0;
		var suffix:String = name.substr(hashIndex + 1);
		for (i in 0...suffix.length) {
			var c:Int = suffix.charCodeAt(i);
			if (c < 48 || c > 57) return 0;
		}
		return Std.parseInt(suffix);
	}

	static function matchesLocalAccount(name:String):Bool {
		if (!isLoggedIn() || accountID <= 0 || name == null || name == "") return false;
		if (name == accountName || name == displayName) return true;
		if (accountName != null && accountName.length > 14 && name == accountName.substr(0, 14)) return true;
		return false;
	}

	static function requestUserDetails(userID:Int):Void {
		if (!isSupported() || userID <= 0) return;
		if (userDetailsLoaded.get(userID) == true || userDetailsLoading.get(userID) == true) return;
		userDetailsLoading.set(userID, true);
		var addr:String = OnlineClient.getDefaultServer();
		sys.thread.Thread.create(function() {
			var data:Dynamic = null;
			var status:Int = 0;
			try {
				var http = new Http(OnlineClient.addressToUrl(addr) + "/api/user/" + userID);
				http.setHeader("Accept", "application/json");
				http.onStatus = function(code:Int) status = code;
				http.onData = function(d:String) {
					if (d == null || d.trim() == "") return;
					try { data = Json.parse(d); } catch (_:Dynamic) {}
				};
				http.onError = function(_:String) {};
				http.request(false);
				if (status < 200 || status >= 300) data = null;
			} catch (_:Dynamic) {}
			var out:Dynamic = data;
			OnlineClient.runOnMain(function() {
				userDetailsLoading.remove(userID);
				userDetailsLoaded.set(userID, true);
				if (out != null) {
					if (out.role != null) userDirectoryRole.set(userID, Std.string(out.role));
					if (out.roleColor != null && Std.string(out.roleColor) != "") userDirectoryRoleColor.set(userID, Std.string(out.roleColor));
					else userDirectoryRoleColor.remove(userID);
					if (out.club != null && Std.string(out.club) != "") userDirectoryClub.set(userID, Std.string(out.club));
					else userDirectoryClub.remove(userID);
					if (out.profileHue != null) userDirectoryProfileHue.set(userID, parseHue(out.profileHue, 250));
					var detailHue2:Null<Float> = parseNullableHue(out.profileHue2);
					if (detailHue2 != null) userDirectoryProfileHue2.set(userID, detailHue2);
					else userDirectoryProfileHue2.remove(userID);
					if (isLoggedIn() && accountID == userID) {
						if (out.role != null) role = Std.string(out.role);
						roleColor = out.roleColor != null ? Std.string(out.roleColor) : "";
						club = out.club != null ? Std.string(out.club) : "";
						if (out.profileHue != null) profileHue = parseHue(out.profileHue, profileHue);
						profileHue2 = parseNullableHue(out.profileHue2);
						saveSession();
						cacheLocalAccount();
					}
				}
				ChatBox.refreshNames();
			});
		});
	}

	static function resolveUserIdentity(name:String):{baseName:String, role:String, roleColor:String, club:String, profileHue:Float, profileHue2:Null<Float>} {
		load();
		if (name == null) name = "";
		if (isSupported() && matchesLocalAccount(name)) {
			return {
				baseName: getDisplayName(),
				role: role != null ? role : "",
				roleColor: roleColor != null ? roleColor : "",
				club: club != null ? club : "",
				profileHue: profileHue,
				profileHue2: profileHue2
			};
		}
		if (!isSupported() || name == "") return {baseName: name, role: "", roleColor: "", club: "", profileHue: 250, profileHue2: null};
		var userID:Int = parseIDFromName(name);
		if (userID <= 0 && userDirectory.exists(name)) userID = userDirectory.get(name);
		var baseName:String = name;
		if (userDirectoryDisplayName.exists(name)) {
			var disp:String = userDirectoryDisplayName.get(name);
			if (disp != null && disp != "") baseName = disp;
		}
		var userRole:String = userID > 0 && userDirectoryRole.exists(userID) ? userDirectoryRole.get(userID) : "";
		var userRoleColor:String = userID > 0 && userDirectoryRoleColor.exists(userID) ? userDirectoryRoleColor.get(userID) : "";
		var userClub:String = userID > 0 && userDirectoryClub.exists(userID) ? userDirectoryClub.get(userID) : "";
		var userProfileHue:Float = userID > 0 && userDirectoryProfileHue.exists(userID) ? userDirectoryProfileHue.get(userID) : 250;
		var userProfileHue2:Null<Float> = userID > 0 && userDirectoryProfileHue2.exists(userID) ? userDirectoryProfileHue2.get(userID) : null;
		if (userID > 0) requestUserDetails(userID);
		return {baseName: baseName, role: userRole == null ? "" : userRole, roleColor: userRoleColor == null ? "" : userRoleColor, club: userClub == null ? "" : userClub, profileHue: userProfileHue, profileHue2: userProfileHue2};
	}

	static function formatIdentity(baseName:String, role:String, club:String):String {
		var out:String = baseName == null ? "" : baseName;
		if (club != null && club != "") out += " [" + club + "]";
		if (role != null && role != "" && role != "Member") out += " (" + role + ")";
		return out;
	}

	public static function formatDisplayName(name:String):String {
		if (name == null) return "";
		if (name == "" || !isSupported()) return name;
		var info = resolveUserIdentity(name);
		return formatIdentity(info.baseName, info.role, info.club);
	}

	public static function getRoleColorHex(name:String):String {
		if (name == null || name == "" || !isSupported()) return "";
		return resolveUserIdentity(name).roleColor;
	}

	public static function getProfileColors(name:String):{hue:Float, hue2:Null<Float>} {
		if (name == null || name == "" || !isSupported()) return {hue: 250, hue2: null};
		var info = resolveUserIdentity(name);
		return {hue: info.profileHue, hue2: info.profileHue2};
	}

	public static function formatChatLine(content:String):{text:String, nameEnd:Int, roleColor:String} {
		if (content == null) return {text: "", nameEnd: 0, roleColor: ""};
		if (content == "" || !isSupported()) return {text: content, nameEnd: 0, roleColor: ""};
		load();
		var names:Array<String> = [];
		if (isLoggedIn() && accountName != null && accountName != "") names.push(accountName);
		if (OnlineClient.room != null && OnlineClient.room.state != null) {
			var state:RoomState = OnlineClient.getRoomState();
			if (state != null && state.players != null) {
				for (sid => p in state.players) if (p != null && p.name != null && p.name != "" && !names.contains(p.name)) names.push(p.name);
			}
		}
		for (raw in userDirectoryDisplayName.keys()) {
			if (raw != null && raw != "" && !names.contains(raw)) names.push(raw);
		}
		names.sort(function(a, b) {
			if (a.length > b.length) return -1;
			if (a.length < b.length) return 1;
			return 0;
		});
		for (raw in names) {
			var info = resolveUserIdentity(raw);
			var decorated:String = formatIdentity(info.baseName, info.role, info.club);
			var out:String = null;
			var nameEnd:Int = 0;
			if (content.startsWith(raw + ": ") || content.startsWith(raw + " has ") || content.startsWith(raw + " is ")) {
				out = decorated + content.substr(raw.length);
				nameEnd = decorated.length;
			} else if (content.startsWith("> " + raw + " ")) {
				out = "> " + decorated + content.substr(2 + raw.length);
				nameEnd = 2 + decorated.length;
			}
			if (out != null) return {text: out, nameEnd: nameEnd, roleColor: info.roleColor != null ? info.roleColor : ""};
		}
		return {text: content, nameEnd: 0, roleColor: ""};
	}

	public static function formatChatContent(content:String):String {
		return formatChatLine(content).text;
	}

	public static function resolveUserIDByName(name:String, callback:(Null<Int>)->Void):Void {
		load();
		if (name == null || name == "") {
			callback(null);
			return;
		}
		if (!isSupported()) {
			callback(null);
			return;
		}
		var parsedID:Int = parseIDFromName(name);
		if (parsedID > 0) {
			callback(parsedID);
			return;
		}
		if (matchesLocalAccount(name)) {
			callback(accountID);
			return;
		}
		loadUserDirectory(function() {
			callback(userDirectory.get(name));
		});
	}

	public static function fetchUserAvatar(userID:Int, callback:(haxe.io.Bytes)->Void):Void {
		if (!isSupported() || userID <= 0) {
			callback(null);
			return;
		}
		var addr:String = OnlineClient.getDefaultServer();
		sys.thread.Thread.create(function() {
			var bytes:haxe.io.Bytes = null;
			var status:Int = 0;
			try {
				var http = new Http(OnlineClient.addressToUrl(addr) + "/api/user/avatar/" + userID);
				http.onStatus = function(code:Int) status = code;
				http.onData = function(_:String) {};
				http.onError = function(_:String) {};
				http.request(false);
				if (status >= 200 && status < 300 && http.responseBytes != null && http.responseBytes.length > 0)
					bytes = http.responseBytes;
			} catch (_:Dynamic) {}
			var out:haxe.io.Bytes = bytes;
			OnlineClient.runOnMain(function() {
				callback(out);
			});
		});
	}

	public static function resolveUserAvatar(name:String, callback:(haxe.io.Bytes)->Void):Void {
		if (!isSupported() || name == null || name == "") {
			callback(null);
			return;
		}
		resolveUserIDByName(name, function(userID:Null<Int>) {
			if (userID == null || userID <= 0) {
				callback(null);
				return;
			}
			if (userDirectoryLoaded && userDirectoryHasAvatar.exists(userID) && !userDirectoryHasAvatar.get(userID)) {
				callback(null);
				return;
			}
			fetchUserAvatar(userID, callback);
		});
	}

	public static function isSupported():Bool {
		return OnlineClient.isCodenameServer();
	}

	public static function hasCredentials():Bool {
		load();
		return token != null && token != "";
	}

	public static function isLoggedIn():Bool {
		load();
		return isSupported() && loggedIn && token != null && token != "";
	}

	public static function getAuthToken():String {
		load();
		return isSupported() && loggedIn && token != null && token != "" ? token : null;
	}

	public static function getAccountName():String {
		load();
		return isSupported() ? displayName : null;
	}

	public static function getDisplayName():String {
		load();
		if (!isSupported()) return "";
		if (displayName != null && displayName != "") return displayName;
		if (accountName != null && accountName != "" && accountID > 0) return accountName + "#" + accountID;
		return accountName != null ? accountName : "";
	}

	static function saveSession():Void {
		var path = getSavePath();
		try {
			var dir = Path.directory(path);
			if (dir != null && dir != "" && !FileSystem.exists(dir)) FileSystem.createDirectory(dir);
			File.saveContent(path, Json.stringify({
				id: accountID,
				name: accountName,
				displayName: displayName,
				role: role,
				roleColor: roleColor,
				club: club,
				profileHue: profileHue,
				profileHue2: profileHue2,
				token: token,
				server: OnlineClient.getDefaultServer()
			}));
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to save codename_online_auth.json: ' + Std.string(e));
		}
	}

	static function applySession(data:Dynamic, fallbackToken:String):Bool {
		if (data == null) return false;
		var newToken:String = data.token != null ? Std.string(data.token) : fallbackToken;
		if (newToken == null) newToken = token;
		if (newToken == null || newToken == "") return false;
		accountID = data.id != null ? Std.int(data.id) : accountID;
		accountName = data.name != null ? Std.string(data.name) : accountName;
		displayName = data.displayName != null ? Std.string(data.displayName) : (accountName != "" && accountID > 0 ? accountName + "#" + accountID : accountName);
		role = data.role != null ? Std.string(data.role) : role;
		roleColor = data.roleColor != null ? Std.string(data.roleColor) : "";
		club = data.club != null ? Std.string(data.club) : "";
		if (data.profileHue != null) profileHue = parseHue(data.profileHue, profileHue);
		profileHue2 = parseNullableHue(data.profileHue2);
		token = newToken;
		loggedIn = true;
		saveSession();
		cacheLocalAccount();
		syncNickname();
		ChatBox.refreshNames();
		return true;
	}

	public static function logout():Void {
		load();
		token = null;
		accountID = 0;
		accountName = "";
		displayName = "";
		role = "";
		roleColor = "";
		club = "";
		profileHue = 250;
		profileHue2 = null;
		loggedIn = false;
		try {
			var path = getSavePath();
			if (FileSystem.exists(path)) FileSystem.deleteFile(path);
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to delete codename_online_auth.json: ' + Std.string(e));
		}
		ChatBox.refreshNames();
	}

	static function request(method:String, path:String, body:Dynamic, useAuth:Bool, callback:(String, Dynamic)->Void):Void {
		load();
		sys.thread.Thread.create(function() {
			var err:String = null;
			var data:Dynamic = null;
			var status:Int = 0;
			try {
				var http = new Http(OnlineClient.addressToUrl(OnlineClient.getDefaultServer()) + path);
				http.setHeader("Accept", "application/json");
				if (body != null) {
					http.setHeader("Content-Type", "application/json");
					http.setPostData(Json.stringify(body));
				}
				if (useAuth && token != null && token != "")
					http.setHeader("Authorization", "Bearer " + token);
				http.onStatus = function(code:Int) status = code;
				http.onData = function(d:String) {
					if (d != null && d.trim() != "") {
						try { data = Json.parse(d); }
						catch (_:Dynamic) { data = d; }
					}
				};
				http.onError = function(e:String) {
					if (status == 401) err = "Invalid User Token!";
					else if (status == 403) err = "Account suspended!";
					else if (status == 400) err = "Invalid account request!";
					else if (status == 413) err = "Request is too large!";
					else err = e != null ? e : "Request failed";
					var responseBody:String = http.responseData;
					if (responseBody != null && responseBody.trim() != "") {
						try {
							var parsed:Dynamic = Json.parse(responseBody);
							if (parsed != null && parsed.error != null) err = Std.string(parsed.error);
							else err = responseBody;
						} catch (_:Dynamic) {
							err = responseBody;
						}
					}
				};
				http.request(method == "POST");
				if (err == null && (status < 200 || status >= 300)) {
					if (status == 401) err = "Invalid User Token!";
					else if (status == 403) err = "Account suspended!";
					else if (status == 400) err = "Invalid account request!";
					else if (status == 413) err = "Request is too large!";
					else err = status > 0 ? 'Http Error #' + status : "Request failed";
				}
			} catch (e:Dynamic) {
				if (err == null) err = Std.string(e);
			}
			var outErr:String = err;
			var outData:Dynamic = data;
			OnlineClient.runOnMain(function() {
				if (callback != null) callback(outErr, outData);
			});
		});
	}

	public static function registerAccount(username:String, callback:(String, Dynamic)->Void):Void {
		if (!isSupported()) {
			if (callback != null) callback("Accounts are not allowed on Psych Online.", null);
			return;
		}
		username = username == null ? "" : username.trim();
		if (username.length < 3) {
			if (callback != null) callback("Username must be at least 3 characters.", null);
			return;
		}
		if (username.length > 20) {
			if (callback != null) callback("Username must be at most 20 characters.", null);
			return;
		}
		if (username.indexOf("#") >= 0) {
			if (callback != null) callback("Username cannot contain #.", null);
			return;
		}
		request("POST", "/api/auth/register", {username: username}, false, function(err:String, data:Dynamic) {
			if (err == null && (data == null || !applySession(data, data != null ? data.token : null)))
				err = "The server did not return an account token.";
			if (err == null && token != null && token != "")
				Clipboard.text = token;
			if (callback != null) callback(err, data);
		});
	}

	public static function loginWithToken(userToken:String, callback:(String, Dynamic)->Void):Void {
		if (!isSupported()) {
			if (callback != null) callback("Accounts are not allowed on Psych Online.", null);
			return;
		}
		var t:String = userToken == null ? "" : userToken.trim();
		if (t == "") {
			if (callback != null) callback("Please enter your User Token.", null);
			return;
		}
		request("POST", "/api/auth/login", {token: t}, false, function(err:String, data:Dynamic) {
			if (err == null && (data == null || !applySession(data, t)))
				err = "Invalid User Token!";
			if (callback != null) callback(err, data);
		});
	}

	public static function renameAccount(username:String, callback:(String, Dynamic)->Void):Void {
		if (!isSupported()) {
			if (callback != null) callback("Accounts are not allowed on Psych Online.", null);
			return;
		}
		load();
		if (!isLoggedIn()) {
			if (callback != null) callback("Not logged in.", null);
			return;
		}
		username = username == null ? "" : username.trim();
		if (username.length < 3) {
			if (callback != null) callback("Username must be at least 3 characters.", null);
			return;
		}
		if (username.length > 20) {
			if (callback != null) callback("Username must be at most 20 characters.", null);
			return;
		}
		if (username.indexOf("#") >= 0) {
			if (callback != null) callback("Username cannot contain #.", null);
			return;
		}
		request("POST", "/api/account/rename", {username: username}, true, function(err:String, data:Dynamic) {
			if (err == null) {
				if (data != null && data.name != null) accountName = Std.string(data.name);
				else accountName = username;
				if (data != null && data.displayName != null) displayName = Std.string(data.displayName);
				else displayName = accountName + (accountID > 0 ? "#" + accountID : "");
				if (accountID > 0) {
					if (userDirectoryDisplayName.exists(accountName)) userDirectoryDisplayName.set(accountName, displayName);
					for (k => v in userDirectoryDisplayName) {
						if (v != null && Std.string(v).endsWith("#" + accountID)) {
							userDirectoryDisplayName.set(k, displayName);
						}
					}
				}
				saveSession();
				syncNickname();
				ChatBox.refreshNames();
			}
			if (callback != null) callback(err, data);
		});
	}

	public static function refresh(?callback:(String, Dynamic)->Void):Void {
		load();
		if (!isSupported()) {
			if (callback != null) callback("Accounts are not allowed on Psych Online.", null);
			return;
		}
		if (!hasCredentials()) {
			loggedIn = false;
			if (callback != null) callback(null, null);
			return;
		}
		var oldToken:String = token;
		request("GET", "/api/account/me", null, true, function(err:String, data:Dynamic) {
			if (err == null && data != null)
				applySession(data, oldToken);
			if (callback != null) callback(err, data);
		});
	}
}
#end
