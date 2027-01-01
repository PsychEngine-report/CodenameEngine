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

using StringTools;

class OnlineAuth {
	public static var accountID:Int = 0;
	public static var accountName:String = "";
	public static var displayName:String = "";
	public static var role:String = "";
	public static var token:String = null;
	public static var loggedIn:Bool = false;
	private static var loaded:Bool = false;
	private static var savePath:String = null;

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
					accountID = data.id != null ? Std.int(data.id) : 0;
					accountName = data.name != null ? Std.string(data.name) : "";
					displayName = data.displayName != null ? Std.string(data.displayName) : accountName;
					role = data.role != null ? Std.string(data.role) : "";
					token = data.token != null ? Std.string(data.token) : null;
				}
			}
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to load codename_online_auth.json: ' + Std.string(e));
		}
		loggedIn = token != null && token != "";
		if (loggedIn && isSupported()) syncNickname();
	}

	public static function syncNickname():Void {
		if (!isSupported() || !loggedIn || accountName == null || accountName == "") return;
		if (funkin.options.Options.onlineNickname != accountName) {
			funkin.options.Options.onlineNickname = accountName;
			funkin.options.Options.save();
		}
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
				token: token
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
		token = newToken;
		loggedIn = true;
		saveSession();
		syncNickname();
		return true;
	}

	public static function logout():Void {
		load();
		token = null;
		accountID = 0;
		accountName = "";
		displayName = "";
		role = "";
		loggedIn = false;
		try {
			var path = getSavePath();
			if (FileSystem.exists(path)) FileSystem.deleteFile(path);
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to delete codename_online_auth.json: ' + Std.string(e));
		}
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
				saveSession();
				syncNickname();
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
