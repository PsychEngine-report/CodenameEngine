package funkin.online;

#if ONLINE_ENABLED

import funkin.game.PlayState;
import funkin.game.StrumLine;
import funkin.online.schema.Player;
import funkin.online.schema.RoomState;
import funkin.options.Options;

using StringTools;

/**
 * Public, script-friendly API for Codename Engine's multiplayer.
 *
 * Mods should use these helpers instead of assuming two fixed 4-key strumlines.
 * The active chart keeps its own strumlines (key counts, characters, positions);
 * a network player is mapped to the chart side matching their `bfSide` flag.
 */
class Online {
	public static inline function isConnected():Bool
		return OnlineClient.isConnected();

	public static inline function getRoomState():RoomState
		return OnlineClient.getRoomState();

	public static inline function getServerType():String
		return OnlineClient.getServerType();

	public static inline function isCodenameServer():Bool
		return OnlineClient.isCodenameServer();

	public static inline function isPsychServer():Bool
		return OnlineClient.isPsychServer();

	public static inline function isLoggedIn():Bool
		return OnlineAuth.isLoggedIn();

	public static inline function getAccountName():Null<String>
		return OnlineAuth.getAccountName();

	public static function registerAccount(username:String, callback:(String, Dynamic)->Void):Void
		OnlineAuth.registerAccount(username, callback);

	public static function loginWithToken(token:String, callback:(String, Dynamic)->Void):Void
		OnlineAuth.loginWithToken(token, callback);

	public static function logoutAccount():Void
		OnlineAuth.logout();

	public static inline function getSelfSID():String
		return OnlineClient.getSelfSID();

	public static function getSelf():Player
		return OnlineClient.getPlayerSelf();

	public static function getPlayer(sid:String):Player {
		if (!isConnected() || sid == null) return null;
		return getRoomState().players.get(sid);
	}

	public static function getPlayers():Array<{sid:String, player:Player}> {
		var arr:Array<{sid:String, player:Player}> = [];
		if (!isConnected()) return arr;
		for (sid => player in getRoomState().players) arr.push({sid: sid, player: player});
		return arr;
	}

	public static function listPlayersBySide(isBfSide:Bool):Array<{sid:String, player:Player}> {
		var arr = [];
		if (!isConnected()) return arr;
		for (sid => player in getRoomState().players)
			if (player.bfSide == isBfSide) arr.push({sid: sid, player: player});
		return arr;
	}

	public static function getPlayerCount():Int {
		return isConnected() ? getRoomState().players.length : 0;
	}

	public static function isHost():Bool {
		return isConnected() && getRoomState() != null && getRoomState().host == OnlineClient.getSelfSID();
	}

	public static function hasPerms():Bool {
		return isConnected() && (isHost() || getRoomState().anarchyMode);
	}

	// Whether the local player is playing the boyfriend (type 1) side.
	public static function playsAsBF():Bool {
		if (!isConnected()) {
			return PlayState.instance != null ? !PlayState.opponentMode : true;
		}
		if (getRoomState().royalMode) return !getRoomState().royalModeDadSide;
		var self = getSelf();
		return self == null ? true : self.bfSide;
	}

	public static function send(type:Dynamic, ?message:Dynamic) {
		OnlineClient.send(type, message);
	}

	public static function onMessage(type:String, callback:Dynamic->Void) {
		OnlineClient.onMessage(type, callback);
	}

	public static function clearListeners() {
		OnlineClient.clearMessageListeners();
	}

	public static function sendCustom(type:String, ?payload:Dynamic) {
		OnlineClient.send("custom", [type, payload]);
	}

	public static function sendCustomTo(sid:String, type:String, ?payload:Dynamic) {
		OnlineClient.send("customTo", [sid, type, payload]);
	}

	public static function sendGlobalMessage(message:String, ?callback:(Bool, String)->Void) {
		OnlineClient.postFrontMessage(message, callback);
	}

	public static function sendStatus(text:String) {
		OnlineClient.send("status", text);
	}

	public static function getStrumLinesForPlayer(sid:String):Array<StrumLine> {
		if (PlayState.instance == null) return [];
		var player = getPlayer(sid);
		return PlayState.instance.getOnlineStrumLinesForSide(player == null ? true : player.bfSide);
	}

	public static function getLocalStrumLines():Array<StrumLine> {
		if (PlayState.instance == null) return [];
		return PlayState.instance.getLocalStrumLines();
	}

	public static function getStrumLinesForSide(isBfSide:Bool):Array<StrumLine> {
		if (PlayState.instance == null) return [];
		return PlayState.instance.getOnlineStrumLinesForSide(isBfSide);
	}

	public static function getCharactersForPlayer(sid:String):Array<funkin.game.Character> {
		if (PlayState.instance == null) return [];
		return PlayState.instance.getOnlineCharactersForPlayer(sid);
	}

	public static function getCharacterForPlayer(sid:String, lineIdx:Int = -1, charIdx:Int = -1):funkin.game.Character {
		if (PlayState.instance == null) return null;
		return PlayState.instance.getOnlineCharacterForPlayer(sid, lineIdx, charIdx);
	}

	public static function setCharacterSync(sid:String, enabled:Bool):Void {
		if (PlayState.instance != null) PlayState.instance.setOnlineCharacterSync(sid, enabled);
	}
	public static function isCharacterSyncEnabled(sid:String):Bool {
		return PlayState.instance == null ? true : PlayState.instance.isOnlineCharacterSyncEnabled(sid);
	}
	public static function setCharacterSyncForSide(isBfSide:Bool, enabled:Bool):Void {
		if (PlayState.instance != null) PlayState.instance.setOnlineCharacterSyncForSide(isBfSide, enabled);
	}
	public static function setCharacterSyncAll(enabled:Bool):Void {
		if (PlayState.instance != null) PlayState.instance.setOnlineCharacterSyncAll(enabled);
	}
	public static function setCharacterAnimSync(animName:String, enabled:Bool):Void {
		if (PlayState.instance != null) PlayState.instance.setOnlineCharacterAnimSync(animName, enabled);
	}
	public static function disableCharacterAnimSync(animName:String):Void {
		setCharacterAnimSync(animName, false);
	}
	public static function enableCharacterAnimSync(animName:String):Void {
		setCharacterAnimSync(animName, true);
	}
	public static function isCharacterAnimSyncEnabled(animName:String):Bool {
		return PlayState.instance == null ? true : PlayState.instance.isOnlineCharacterAnimSyncEnabled(animName);
	}
	public static function getPlayerAccuracyPercent(player:Player):Float {
		if (player == null) return 0;
		var sicks = (player.sicks : Float), goods = (player.goods : Float), bads = (player.bads : Float), shits = (player.shits : Float), misses = (player.misses : Float);
		var totalPlayed = sicks + goods + bads + shits + misses;
		if (totalPlayed <= 0) return 0;
		var hit = sicks * 1.0 + goods * 0.75 + bads * 0.45 + shits * 0.25;
		return Math.round(Math.min(1, Math.max(0, hit / totalPlayed)) * 10000) / 100;
	}

	public static function getPlayerRating(player:Player):String {
		if (player == null) return "Clear";
		var misses = (player.misses : Int), goods = (player.goods : Int), bads = (player.bads : Int), shits = (player.shits : Int), sicks = (player.sicks : Int);
		if (misses < 1) {
			if (bads > 0 || shits > 0) return "FC";
			if (goods > 0) return "GFC";
			if (sicks > 0) return "SFC";
		}
		else if (misses < 10) return "SDCB";
		return "Clear";
	}

	public static function getNickname():String {
		return OnlineClient.getNickname();
	}

	public static function getRoomSecret(?forceAddress:Bool = false):String {
		return OnlineClient.getRoomSecret(forceAddress);
	}

	public static function getLastAlert():Null<String> {
		return OnlineClient.lastAlert;
	}

	public static function tr(key:String, ?def:String, ?params:Array<Dynamic>):String {
		var id = "online." + key;
		return funkin.backend.utils.TranslationUtil.translate(id, params, def != null ? def : key);
	}

}
#end
