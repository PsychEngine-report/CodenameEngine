package funkin.online;

#if ONLINE_ENABLED

import flixel.FlxG;
import funkin.backend.assets.ModsFolder;
import funkin.backend.assets.Paths;
import funkin.backend.system.Flags;
import funkin.backend.system.Logs;
import funkin.backend.system.Main;
import funkin.game.PlayState;
import funkin.online.schema.Player;
import funkin.online.schema.RoomState;
import haxe.Http;
import haxe.Json;
import haxe.crypto.Md5;
import haxe.ds.StringMap;
import io.colyseus.Client;
import io.colyseus.Room;
import io.colyseus.error.HttpException;
import openfl.Assets;

using StringTools;

/**
 * Base Colyseus client for the server.
 *
 * The room callbacks come from Colyseus' websocket thread. Everything that
 * touches Flixel/OpenFL is therefore marshalled to the main thread through
 * `runOnMain`, which is drained from `FlxG.signals.postUpdate`.
 */
class OnlineClient {
	/** Game room protocol expected by the server. */
	public static inline var CLIENT_PROTOCOL:Int = 11;
	/** Network/chat room protocol. */
	public static inline var NETWORK_PROTOCOL:Int = 8;

	public static var DEFAULT_SERVERS:Array<String> = [
		"wss://cne-online.onrender.com",
		"wss://funkin.sniro.boo",
		"wss://peo-us-east.onrender.com",
		"wss://gettinfreaky.onrender.com"
	];

	public static var client:Client = null;
	public static var room:Room<RoomState> = null;
	public static var address:String = null;
	public static var connecting:Bool = false;
	public static var reconnecting:Bool = false;
	public static var serverAddresses:Array<String> = DEFAULT_SERVERS.copy();
	public static var initialised:Bool = false;

	public static var lastAlert:String = null;
	public static var alertVersion:Int = 0;
	public static var chatHistory:Array<String> = [];

	private static var mainQueue:Array<Void->Void> = [];
	private static var queueMutex = new sys.thread.Mutex();

	private static var coreListeners:StringMap<Array<Dynamic->Void>> = new StringMap();
	private static var stateListeners:StringMap<Array<Dynamic->Void>> = new StringMap();
	private static var boundMessages:StringMap<Bool> = new StringMap();
	private static var coreRegistered:Bool = false;

	private static var KNOWN_MESSAGES:Array<String> = [
		"ping", "gameStarted", "alert", "requestSkin", "checkChart", "checkStage",
		"startSong", "endSong", "noteHit", "noteMiss", "strumPlay", "charPlay",
		"custom", "log", "chat", "notification", "roominvite", "friendOnlineNotif",
		"batchLog"
	];

	public static function init() {
		if (initialised) return;
		initialised = true;
		FlxG.signals.postUpdate.add(processMainQueue);
		FlxG.signals.focusLost.add(function() {
			if (room != null) applyOnlineFocus(true);
		});
		if (!coreRegistered) {
			coreRegistered = true;
			addCore("ping", _ -> send("pong"));
			addCore("alert", onAlertMessage);
			addCore("gameStarted", onGameStartedMessage);
			addCore("requestSkin", _ -> send("setSkin", null));
			addCore("checkChart", _ -> verifyCurrentChart());
			addCore("checkStage", _ -> {});
			addCore("log", onLogMessage);
			addCore("chat", onChatMessage);
		}
	}

	public static function runOnMain(fn:Void->Void) {
		queueMutex.acquire();
		mainQueue.push(fn);
		queueMutex.release();
	}

	public static function processMainQueue() {
		if (mainQueue.length == 0) return;
		queueMutex.acquire();
		var queue = mainQueue;
		mainQueue = [];
		queueMutex.release();
		for (fn in queue) {
			try { fn(); } catch (e:Dynamic) { Logs.error('[Online] ' + Std.string(e)); }
		}
	}

	public static function addCore(type:String, cb:Dynamic->Void) {
		if (coreListeners == null) coreListeners = new StringMap();
		var list = coreListeners.get(type);
		if (list == null) coreListeners.set(type, list = []);
		list.push(cb);
		bindMessage(type);
	}

	public static function onMessage(type:String, cb:Dynamic->Void) {
		init();
		if (stateListeners == null) stateListeners = new StringMap();
		var list = stateListeners.get(type);
		if (list == null) stateListeners.set(type, list = []);
		list.push(cb);
		bindMessage(type);
	}

	public static function clearMessageListeners() {
		stateListeners = new StringMap();
	}

	private static function bindMessage(type:String) {
		if (room == null || boundMessages.exists(type)) return;
		boundMessages.set(type, true);
		room.onMessage(type, function(msg:Dynamic) {
			runOnMain(() -> dispatchMessage(type, msg));
		});
	}

	private static function ensureRoomMessageHandlers(r:Room<RoomState>) {
		boundMessages = new StringMap();
		for (type in KNOWN_MESSAGES) bindMessage(type);
		for (type in stateListeners.keys()) bindMessage(type);
	}

	private static function dispatchMessage(type:String, msg:Dynamic) {
		var core = coreListeners.get(type);
		if (core != null) for (cb in core.copy()) {
			try { cb(msg); } catch (e:Dynamic) { Logs.error('[Online] $type core listener: ' + Std.string(e)); }
		}
		var listeners = stateListeners.get(type);
		if (listeners != null) for (cb in listeners.copy()) {
			try { cb(msg); } catch (e:Dynamic) { Logs.error('[Online] $type listener: ' + Std.string(e)); }
		}
	}

	private static function onAlertMessage(message:Dynamic) {
		if (message == null) return;
		var title:String = null;
		var body:String = null;
		if (message is String) {
			body = cast message;
		} else if (message is Array && (message:Array<Dynamic>).length > 1) {
			title = Std.string((message:Array<Dynamic>)[0]);
			body = Std.string((message:Array<Dynamic>)[1]);
		} else {
			body = Std.string(message);
		}
		lastAlert = title != null ? title + '\n' + body : body;
		alertVersion++;
		Logs.warn('[Online] ' + lastAlert);
		if (title != null) Alert.alert(title, body);
		else Alert.alert(body);
	}

	private static function onLogMessage(message:Dynamic) {
		var text:String = Std.string(message);
		try {
			var parsed:Dynamic = (message is String) ? Json.parse(cast message) : message;
			if (parsed != null && parsed.content != null) text = Std.string(parsed.content);
		} catch (_:Dynamic) {}
		chatHistory.push(text);
		if (chatHistory.length > 100) chatHistory.shift();
	}

	private static function onChatMessage(message:Dynamic) {
		chatHistory.push('<Chat> ' + Std.string(message));
		if (chatHistory.length > 100) chatHistory.shift();
	}

	private static function onGameStartedMessage(_:Dynamic) {
		if (room == null || room.state == null) return;
		var state = room.state;
		startSongFromState(state);
	}

	private static function difficultyFromState(state:RoomState):String {
		var diffIdx:Int = state.diff == null ? 0 : Std.int(cast state.diff);
		if (state.diffList != null && diffIdx >= 0 && diffIdx < state.diffList.items.length)
			return state.diffList.items[diffIdx];
		if (state.song != null && state.folder != null && state.song != state.folder && state.song.startsWith(state.folder + '-'))
			return state.song.substr(state.folder.length + 1);
		if (state.song != null && state.song != "")
			return state.song;
		return Flags.DEFAULT_DIFFICULTY;
	}

	public static function resolveChartPath(state:RoomState):{song:String, difficulty:String, path:String} {
		var song = state.folder != null ? state.folder : "";
		var difficulty = difficultyFromState(state);
		return {song: song, difficulty: difficulty, path: Paths.chart(song, difficulty)};
	}

	public static function verifyCurrentChart():Bool {
		if (room == null || room.state == null) return false;
		var state = room.state;
		if (state.folder == null || state.folder == "") return false;
		var info = resolveChartPath(state);
		if (Assets.exists(info.path)) {
			try {
				var raw = Assets.getText(info.path);
				send("verifyChart", Md5.encode(raw));
				return true;
			} catch (e:Dynamic) { Logs.error('[Online] Failed to hash chart: ' + Std.string(e)); }
		}
		return false;
	}

	public static function startSongFromState(state:RoomState) {
		if (state == null || state.folder == null || state.folder == "") return;
		var info = resolveChartPath(state);
		if (!Assets.exists(info.path)) {
			onAlertMessage('Missing chart ${info.song}/${info.difficulty}. Ask the host for the matching mod.');
			return;
		}
		var modDir = state.modDir != null ? state.modDir : "";
		if (modDir != "" && ModsFolder.currentModFolder != modDir) {
			onAlertMessage('Room expects mod "$modDir". Load it in the Mods folder before playing online.');
			return;
		}
		var self = getPlayerSelf();
		var bfSide = self != null ? self.bfSide : !PlayState.opponentMode;
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		PlayState.opponentMode = !bfSide;
		PlayState.coopMode = false;
		PlayState.isStoryMode = false;
		PlayState.chartingMode = false;
		PlayState.__loadSong(info.song, info.difficulty, null);
		FlxG.switchState(new PlayState());
	}

	public static function getDefaultServer():String {
		if (funkin.options.Options.onlineServer != null && funkin.options.Options.onlineServer.trim() != "")
			return funkin.options.Options.onlineServer.trim();
		return serverAddresses[0];
	}

	public static function addressToUrl(?s:String):String {
		var a = s ?? getDefaultServer();
		if (a.startsWith("wss://")) return "https://" + a.substr(6);
		if (a.startsWith("ws://")) return "http://" + a.substr(5);
		return a;
	}

	public static function getNickname():String {
		var name = funkin.options.Options.onlineNickname;
		if (name == null || name.trim().length < 3) name = "Player";
		name = StringTools.trim(name);
		if (name.length > 14) name = name.substr(0, 14);
		return name;
	}

	public static function buildOptions():Map<String, Dynamic> {
		var options:Map<String, Dynamic> = [
			"name" => getNickname(),
			"protocol" => CLIENT_PROTOCOL,
			"points" => 0,
			"arrowRGB" => [],
			"gameplaySettings" => new Map<String, Dynamic>(),
			"noteSkin" => "",
			"noteSkinMod" => "",
			"noteSkinURL" => ""
		];
		return options;
	}

	public static function createRoom(?roomName:String, ?onJoin:(err:Dynamic)->Void) {
		if (connecting || room != null) return;
		leaveInternal();
		connecting = true;
		var addr = getDefaultServer();
		var url = addressToUrl(addr) + "/api/create-room";
		Logs.infos('[Online] Creating room via API on ' + addr);
		sys.thread.Thread.create(function() {
			try {
				var http = new Http(url);
				http.setHeader("Content-Type", "application/json");
				var body = JSON.stringify({
					name: roomName ?? "Room",
					protocol: CLIENT_PROTOCOL,
					points: OnlineAuth.hasCredentials() ? OnlineAuth.points : 0,
					arrowRGB: [],
					gameplaySettings: {},
					noteSkin: "",
					noteSkinMod: "",
					noteSkinURL: ""
				});
				http.setPostData(body);
				var responseData:String = null;
				var errStr:String = null;
				http.onData = function(d:String) { responseData = d; };
				http.onError = function(e:String) { errStr = e; };
				try {
					http.request(true);
				} catch (e:Dynamic) {
					if (errStr == null) errStr = Std.string(e);
				}
				// Wait a bit for response
				if (responseData != null && responseData.trim() != "") {
					try {
						var parsed:Dynamic = Json.parse(responseData);
						var roomID:String = parsed.roomId;
						var roomName:String = parsed.name;
						if (roomID != null) {
							Logs.infos('[Online] Room created via API: ' + roomID);
							// Join via WebSocket
							client = new Client(addr);
							client.joinById(roomID, buildOptions(), RoomState, function(err:HttpException, r:Room<RoomState>) {
								_onJoin(err != null ? cast err : null, r, addr, onJoin);
							});
						} else {
							connecting = false;
							runOnMain(() -> { if (onJoin != null) onJoin(errStr || "No room ID returned"); });
						}
					} catch (e:Dynamic) {
						connecting = false;
						runOnMain(() -> { if (onJoin != null) onJoin(e); });
					}
				} else {
					connecting = false;
					runOnMain(() -> { if (onJoin != null) onJoin(errStr || "No response from server"); });
				}
			} catch (e:Dynamic) {
				connecting = false;
				runOnMain(() -> { if (onJoin != null) onJoin(e); });
			}
		});
	}

	public static function joinRoom(roomSecret:String, ?onJoin:(err:Dynamic)->Void) {
		if (connecting || room != null || roomSecret == null) return;
		roomSecret = roomSecret.trim();
		if (roomSecret == "") return;
		leaveInternal();
		connecting = true;
		var roomID = roomSecret;
		var roomAddress = getDefaultServer();
		var split = roomSecret.indexOf(";");
		if (split != -1) {
			roomID = roomSecret.substring(0, split).trim();
			roomAddress = roomSecret.substring(split + 1).trim();
		}
		sys.thread.Thread.create(function() {
			try {
				client = new Client(roomAddress);
				client.joinById(roomID, buildOptions(), RoomState, function(err:HttpException, r:Room<RoomState>) {
					_onJoin(err != null ? cast err : null, r, roomAddress, onJoin);
				});
			} catch (e:Dynamic) {
				connecting = false;
				runOnMain(() -> { if (onJoin != null) onJoin(e); });
			}
		});
	}

	private static function _onJoin(err:Dynamic, r:Room<RoomState>, addr:String, ?onJoin:(err:Dynamic)->Void) {
		if (err != null) {
			connecting = false;
			var msg = Std.string(err);
			if (!(err is String)) {
				var code:Dynamic = Reflect.field(err, "code");
				var emsg:Dynamic = Reflect.field(err, "message");
				if (emsg != null) msg = (code != null ? '$code - ' : '') + Std.string(emsg);
			}
			runOnMain(() -> onAlertMessage('Could not connect: $msg'));
			if (onJoin != null) runOnMain(() -> onJoin(err));
			return;
		}
		room = r;
		address = addr;
		connecting = false;
		reconnecting = false;
		chatHistory = [];
		Logs.infos('[Online] Joined room ' + r.roomId + ' (' + addr + ')');
		ensureRoomMessageHandlers(r);

		r.onError += function(code:Int, e:String) {
			if (code == 524) {
				Logs.warn('[Online] Ignored transient room error 524: ' + e);
				return;
			}
			runOnMain(() -> onAlertMessage('Room error $code: $e'));
		};
		r.onLeave += function(code:Int) {
			var leavingRoom = r;
			runOnMain(() -> {
				if (room != leavingRoom) return;
				room = null;
				client = null;
				connecting = false;
				applyOnlineFocus(false);
				onAlertMessage('Disconnected from room ($code).');
			});
		};
		r.onReconnect += function() {
			runOnMain(() -> onAlertMessage('Reconnected to the room.'));
		};

		// Wait until Colyseus has delivered the first state patch containing us.
		sys.thread.Thread.create(function() {
			var tries = 50;
			while (r.state == null || r.state.players == null || r.state.players.get(r.sessionId) == null) {
				if (tries-- <= 0 || room != r) {
					if (room == r) leaveInternal();
					if (onJoin != null) runOnMain(() -> onJoin("no state data"));
					return;
				}
				Sys.sleep(0.2);
			}
			Logs.infos('[Online] Received initial state, session ' + r.sessionId);
			runOnMain(() -> {
				applyOnlineFocus(true);
				if (onJoin != null) onJoin(null);
			});
		});
	}

	private static function leaveInternal() {
		if (room != null) {
			var oldRoom = room;
			room = null;
			try { oldRoom.teardown(); } catch (_:Dynamic) {}
			try { oldRoom.leave(true); } catch (_:Dynamic) {}
		}
		client = null;
		reconnecting = false;
		connecting = false;
		boundMessages = new StringMap();
	}

	public static function applyOnlineFocus(active:Bool) {
		if (FlxG.game == null) return;
		if (active || room != null) {
			FlxG.autoPause = false;
			FlxG.game.focusLostFramerate = FlxG.drawFramerate;
		} else {
			FlxG.autoPause = funkin.options.Options.autoPause;
			FlxG.game.focusLostFramerate = 30;
		}
	}

	public static function leave(?reason:String) {
		leaveInternal();
		chatHistory = [];
		OnlineClient.clearMessageListeners();
		funkin.online.ChatBox.clearLogs();
		runOnMain(() -> applyOnlineFocus(false));
	}

	public static function isConnected():Bool {
		return room != null && room.state != null;
	}

	public static function getPlayerSelf():Player {
		if (!isConnected()) return null;
		return room.state.players.get(room.sessionId);
	}

	public static function getSelfSID():String {
		return room == null ? null : room.sessionId;
	}

	public static function getRoomSecret(?forceAddress:Bool = false):String {
		if (room == null) return "";
		if (forceAddress || address != getDefaultServer())
			return '${room.roomId};${address}';
		return room.roomId;
	}

	public static function send(type:Dynamic, ?message:Null<Dynamic>) {
		if (type == null) return;
		var doSend = function() {
			if (room == null || room.connection == null) return;
			try { room.send(type, message); } catch (e:Dynamic) { Logs.error('[Online] Failed to send $type: ' + Std.string(e)); }
		};
		runOnMain(doSend);
	}

	public static function sendStatus(text:String) {
		send("status", text);
	}

	public static function sendChat(text:String) {
		if (text == null || text.trim() == "") return;
		text = text.trim();
		if (text.startsWith("/")) send("command", text.substr(1).split(" "));
		else send("chat", text);
	}

	public static function getAvailableRooms(?address:String, callback:(err:Dynamic, rooms:Array<Dynamic>)->Void) {
		var addr = address ?? getDefaultServer();
		sys.thread.Thread.create(function() {
			var http = new Http(addressToUrl(addr) + "/rooms/room");
			http.onData = function(data:String) {
				try {
					var rooms:Array<Dynamic> = Json.parse(data);
					runOnMain(() -> callback(null, rooms));
				} catch (e:Dynamic) {
					runOnMain(() -> callback(e, []));
				}
			};
			http.onError = function(error:String) {
				runOnMain(() -> callback(error, []));
			};
			try { http.request(); } catch (e:Dynamic) { runOnMain(() -> callback(e, [])); }
		});
	}

	public static function postFrontMessage(message:String, ?callback:(Bool, String)->Void):Void {
		message = message == null ? "" : StringTools.trim(message);
		if (message == "") {
			if (callback != null) callback(false, "Empty message");
			return;
		}
		var addr = getDefaultServer();
		sys.thread.Thread.create(function() {
			var ok:Bool = false;
			var err:String = null;
			var status:Int = 0;
			try {
				var http = new Http(addressToUrl(addr) + "/api/sez");
				http.setHeader("Content-Type", "application/json");
				http.setPostData(Json.stringify({message: message}));
				http.onStatus = function(code:Int) status = code;
				http.onData = function(_:String) {
					if (status >= 200 && status < 300) ok = true;
				};
				http.onError = function(e:String) {
					if (err == null) err = e;
				};
				http.request(true);
				if (!ok && err == null) err = status > 0 ? 'Http Error #' + status : 'Request failed';
			} catch (e:Dynamic) {
				if (err == null) err = Std.string(e);
			}
			var outOk:Bool = ok;
			var outErr:String = err;
			runOnMain(function() {
				if (callback != null) callback(outOk, outErr);
			});
		});
	}

	public static function fetchFront(callback:(data:Dynamic)->Void) {
		var addr = address ?? getDefaultServer();
		sys.thread.Thread.create(function() {
			var http = new Http(addressToUrl(addr) + "/api/front");
			http.onData = function(data:String) {
				try {
					var parsed:Dynamic = Json.parse(data);
					runOnMain(() -> callback(parsed));
				} catch (e:Dynamic) { runOnMain(() -> callback(null)); }
			};
			http.onError = function(_:String) runOnMain(() -> callback(null));
			try { http.request(); } catch (e:Dynamic) { runOnMain(() -> callback(null)); }
		});
	}

	/**
	  * Sends the Online `setSong` packet for a Codename chart. Returns true if sent.
	  * will be removed after switching to custom server probably.
	*/
	public static function sendSetSong(songName:String, difficulty:String, ?diffList:Array<String>):Bool {
		if (!isConnected() || room == null) return false;
		var chartPath = Paths.chart(songName, difficulty);
		if (!Assets.exists(chartPath)) {
			onAlertMessage('Missing chart: $songName/$difficulty');
			return false;
		}
		try {
			var raw = Assets.getText(chartPath);
			var diffs = diffList != null && diffList.length > 0 ? diffList : [difficulty];
			var diffIdx = diffs.indexOf(difficulty);
			if (diffIdx < 0) { diffIdx = 0; diffs = [difficulty]; }
			var hash = Md5.encode(raw);
			var songId = songName.toLowerCase().replace(" ", "-") + (difficulty.toLowerCase() == "normal" ? "" : "-" + difficulty.toLowerCase().replace(" ", "-"));
			var data:Array<Dynamic> = [songName, songId, diffIdx, hash, ModsFolder.currentModFolder ?? "", "", diffs];
			send("setSong", data);
			return true;
		} catch (e:Dynamic) {
			onAlertMessage('Failed to send song: ' + Std.string(e));
			return false;
		}
	}

	public static function getServerPlayerCount(?address:String, callback:(count:Null<Int>)->Void) {
		var addr = address ?? getDefaultServer();
		sys.thread.Thread.create(function() {
			var http = new Http(addressToUrl(addr) + "/api/onlinecount");
			http.onData = function(data:String) {
				runOnMain(() -> callback(Std.parseInt(StringTools.trim(data))));
			};
			http.onError = function(_:String) {
				runOnMain(() -> callback(null));
			};
			try { http.request(); } catch (e:Dynamic) { runOnMain(() -> callback(null)); }
		});
	}
}
#end
