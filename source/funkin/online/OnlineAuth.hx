package funkin.online;

#if ONLINE_ENABLED

import haxe.Json;
import haxe.Http;
import haxe.crypto.Base64;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.system.System;
import sys.FileSystem;
import sys.io.File;
import funkin.backend.system.Logs;

/**
  * Psych Online network account authentication (login/register, saved credentials, profile ping).
  * Was used for leaderboard test but now just a leftover that needs to be removed after switching to custom server.
  */
class OnlineAuth {
	public static var authID:String = null;
	public static var authToken:String = null;
	public static var accountName:String = null;
	public static var points:Float = 0;
	public static var loggedIn:Bool = false;
	private static var loaded:Bool = false;
	private static var savePath:String = null;

	public static function getSavePath():String {
		if (savePath == null)
			savePath = System.applicationStorageDirectory + "peo_auth.json";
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
					authID = data.id != null ? Std.string(data.id) : null;
					authToken = data.token != null ? Std.string(data.token) : null;
				}
			}
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to load peo_auth.json: ' + Std.string(e));
		}
		loggedIn = authID != null && authToken != null;
	}

	public static function hasCredentials():Bool {
		load();
		return authID != null && authToken != null;
	}

	public static function isLoggedIn():Bool {
		load();
		return loggedIn;
	}

	public static function save(id:String, token:String):Void {
		load();
		authID = id;
		authToken = token;
		loggedIn = id != null && token != null;
		if (!loggedIn) {
			accountName = null;
			points = 0;
		}
		var path = getSavePath();
		try {
			if (!loggedIn) {
				if (FileSystem.exists(path)) FileSystem.deleteFile(path);
				return;
			}
			var dir = Path.directory(path);
			if (dir != null && dir != "" && !FileSystem.exists(dir)) FileSystem.createDirectory(dir);
			File.saveContent(path, Json.stringify({id: id, token: token}));
		} catch (e:Dynamic) {
			Logs.error('[OnlineAuth] Failed to save peo_auth.json: ' + Std.string(e));
		}
	}

	public static function logout():Void {
		save(null, null);
		accountName = null;
		points = 0;
		loggedIn = false;
	}

	public static function getAuthHeader(?id:String, ?token:String):String {
		load();
		return "Basic " + Base64.encode(Bytes.ofString((id ?? authID) + ":" + (token ?? authToken)));
	}

	public static function saveCredentials(data:Dynamic):Bool {
		if (data == null) return false;
		var id:Dynamic = data.id;
		var token:Dynamic = data.token;
		if (id == null || token == null) return false;
		save(Std.string(id), Std.string(token));
		return true;
	}

	static function parseErrorBody(body:String, fallback:String):String {
		if (body == null || body.trim() == "") return fallback;
		try {
			var parsed:Dynamic = Json.parse(body);
			if (parsed != null && parsed.error != null) return Std.string(parsed.error);
		} catch (_:Dynamic) {}
		return body;
	}

	/** Main-thread callback for an async API request. Error is null on success. */
	public static function requestAPI(path:String, body:Dynamic, callback:(String, Dynamic)->Void):Void {
		load();
		OnlineClient.init();
		sys.thread.Thread.create(function() {
			var url = OnlineClient.addressToUrl() + path;
			var http = new Http(url);
			if (body != null) {
				http.setHeader("Content-Type", "application/json");
				http.setPostData(Json.stringify(body));
			}
			if (authID != null && authToken != null)
				http.setHeader("Authorization", getAuthHeader());

			var data:String = null;
			var err:String = null;
			http.onData = function(d:String) {
				data = d;
			};
			http.onError = function(e:String) {
				err = e;
				var responseBody = http.responseData;
				if (responseBody != null && responseBody.trim() != "")
					err = parseErrorBody(responseBody, e);
			};
			try {
				http.request(body != null);
			} catch (e:Dynamic) {
				if (err == null) err = Std.string(e);
			}

			var parsed:Dynamic = null;
			if (data != null && data.trim() != "") {
				try { parsed = Json.parse(data); }
				catch (_:Dynamic) { parsed = data; }
			}
			if (err != null && parsed != null && !Std.isOfType(parsed, String) && parsed.error != null)
				err = Std.string(parsed.error);

			var outErr:String = err;
			var outData:Dynamic = parsed;
			if (outData == null) outData = data;
			OnlineClient.runOnMain(function() callback(outErr, outData));
		});
	}

	public static function requestRegister(username:String, email:String, ?code:String, callback:(String, Dynamic)->Void):Void {
		var body:Dynamic = {username: username, email: email};
		if (code != null) body.code = code;
		requestAPI("/api/auth/register", body, callback);
	}

	public static function requestLogin(email:String, ?code:String, callback:(String, Dynamic)->Void):Void {
		var body:Dynamic = {email: email};
		if (code != null) body.code = code;
		requestAPI("/api/auth/login", body, callback);
	}

	public static var avatarCache:Map<String, haxe.io.Bytes> = new Map();
	public static var avatarMissing:Map<String, Bool> = new Map();

	public static function fetchUserAvatar(user:String, callback:haxe.io.Bytes->Void):Void {
		load();
		if (user == null || user == "") {
			callback(null);
			return;
		}
		if (avatarCache.exists(user)) {
			callback(avatarCache.get(user));
			return;
		}
		if (avatarMissing.exists(user)) {
			callback(null);
			return;
		}
		OnlineClient.init();
		sys.thread.Thread.create(function() {
			var url = OnlineClient.addressToUrl() + "/api/user/avatar/" + StringTools.urlEncode(user);
			var http = new Http(url);
			if (authID != null && authToken != null)
				http.setHeader("Authorization", getAuthHeader());
			var statusCode:Int = 0;
			var bytes:haxe.io.Bytes = null;
			http.onStatus = function(status:Int) statusCode = status;
			http.onData = function(_:String) {};
			http.onError = function(_:String) {};
			try {
				http.request(false);
				if (statusCode >= 200 && statusCode < 300 && http.responseBytes != null && http.responseBytes.length > 0)
					bytes = http.responseBytes;
			} catch (_:Dynamic) {}
			OnlineClient.runOnMain(function() {
				if (bytes != null) avatarCache.set(user, bytes);
				else avatarMissing.set(user, true);
				callback(bytes);
			});
		});
	}

	public static function ping(?callback:Void->Void):Void {
		load();
		if (authID == null || authToken == null) {
			loggedIn = false;
			if (callback != null) callback();
			return;
		}
		requestAPI("/api/account/me", null, function(err:String, data:Dynamic) {
			if (err == null && data != null && !(data is String) && data.name != null) {
				accountName = Std.string(data.name);
				points = data.points != null ? cast data.points : 0;
				loggedIn = true;
			} else if (err != null) {
				loggedIn = false;
			}
			if (callback != null) callback();
		});
	}
}
#end
