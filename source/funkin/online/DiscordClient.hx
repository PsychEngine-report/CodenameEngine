package funkin.online;

#if ONLINE_ENABLED
#if DISCORD_RPC

import flixel.FlxG;
import flixel.util.FlxSignal;
import funkin.backend.utils.DiscordUtil;
import funkin.backend.utils.DiscordUtil.DPresence;
import funkin.backend.utils.DiscordUtil.DUser;
import funkin.menus.OnlineRoomState;
import funkin.backend.system.Logs;
import funkin.options.Options;
import funkin.backend.system.Flags;
import hxdiscord_rpc.Discord;
import hxdiscord_rpc.Types;
import lime.app.Application;
import sys.thread.Thread;
import flixel.util.FlxSignal.FlxTypedSignal;

class DiscordClient
{
	public static var isInitialized:Bool = false;
	private inline static final _defaultID:String = "1185697129717583982";
	public static var clientID(default, set):String = _defaultID;
	private static var __thread:Thread;
	private static var lastUpdate:Float = 0;
	private static var handlersRegistered:Bool = false;

	public static function check()
	{
		if (Options.discordRPC) initialize();
		else if (isInitialized) shutdown();
	}
	
	public static function prepare()
	{
		if (!isInitialized && Options.discordRPC)
			initialize();

		Application.current.window.onClose.add(function() {
			if (isInitialized) shutdown();
		});
	}

	public static function shutdown()
	{
		isInitialized = false;
		DiscordUtil.shutdown();
	}
	
	private static function onReady(request:cpp.RawConstPointer<DiscordUser>):Void
	{
		final user = DiscordUtil.user;
		var message = '(Discord) Connected to User ';
		if (user != null && user.discriminator != 0)
			message += '($user.username#$user.discriminator)';
		else
			message += '($user.username)';

		Logs.infos(message);
		changePresence();
	}

	private static function onError(errorCode:Int, message:cpp.ConstCharStar):Void
	{
		Logs.error('Discord: Error ($errorCode: ${cast(message, String)})');
	}

	private static function onDisconnected(errorCode:Int, message:cpp.ConstCharStar):Void
	{
		Logs.infos('Discord: Disconnected ($errorCode: ${cast(message, String)})');
	}

	private static function registerHandlers():Void
	{
		if (handlersRegistered) return;
		handlersRegistered = true;
		DiscordUtil.joinRequest.add(onJoinRequest);
		DiscordUtil.joinGame.add(onJoin);
	}

	private static function onJoinRequest(user:DUser):Void
	{
		if (user == null || user.userId == null) return;
		var roomState = OnlineClient.getRoomState();
		if (roomState != null && Online.getPlayerCount() < 6)
			DiscordUtil.respond(user.userId, DiscordUtil.REPLY_YES);
		else
			DiscordUtil.respond(user.userId, DiscordUtil.REPLY_NO);
	}

	private static function onJoin(secret:String):Void
	{
		if (secret == null || secret == "") return;
		FlxG.signals.postUpdate.addOnce(() -> {
			if (OnlineClient.room != null || OnlineClient.isConnected()) OnlineClient.leave();
			LoadingScreen.toggle(true);
			OnlineClient.joinRoom(secret, function(err:Dynamic) {
				LoadingScreen.toggle(false);
				if (err != null) {
					Logs.error('Failed to join room from Discord: $err');
					Alert.alert("Couldn't join room!", Std.string(err));
					return;
				}
				FlxG.switchState(() -> new OnlineRoomState());
			});
		});
	}

	public static function initialize()
	{
		DiscordUtil.reloadJsonData();
		registerHandlers();
		if (DiscordUtil.initialized) {
			Logs.infos('Discord already initialized');
			isInitialized = true;
			return;
		}

		DiscordUtil.init();
		DiscordUtil.loadScript();

		// Wait for Discord to be ready, then update presence
		var checkReady:Void->Void = null;
		checkReady = function() {
			if (DiscordUtil.ready) {
				FlxG.signals.postUpdate.remove(checkReady);
				changePresence();
			}
		};
		FlxG.signals.postUpdate.add(checkReady);

		if (__thread == null)
		{
			__thread = Thread.create(() ->
			{
				while (true)
				{
					if (isInitialized)
					{
						#if DISCORD_DISABLE_IO_THREAD
						Discord.UpdateConnection();
						#end
						Discord.RunCallbacks();
					}
					Sys.sleep(1.0);
				}
			});
		}
		isInitialized = true;
		Logs.infos('Discord Client initialized');
	}

	static var state:String = null;

	public static function changePresence(details:String = 'In the Menus', ?state:String, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float, ?largeImageKey:String)
	{
		if (!Options.discordRPC || !isInitialized) return;
		
		var startTimestamp:Float = 0;
		if (hasStartTimestamp) startTimestamp = Date.now().getTime();
		if (endTimestamp > 0) endTimestamp = startTimestamp + endTimestamp;

		DiscordClient.state = state;
		
		var presence:DPresence = {
			state: state,
			details: details,
			smallImageKey: smallImageKey,
			largeImageKey: largeImageKey,
			largeImageText: null,
			startTimestamp: hasStartTimestamp ? Std.int(startTimestamp / 1000) : null,
			endTimestamp: endTimestamp > 0 ? Std.int(endTimestamp / 1000) : null,
		};
		
		updateOnlinePresence(presence);
		DiscordUtil.changePresenceAdvanced(presence);
	}

	public static function updateOnlinePresence(?presence:Null<DPresence> = null)
	{
		if (!Options.discordRPC || !isInitialized) return;
		
		var p = presence != null ? presence : DiscordUtil.lastPresence;
		if (p == null) p = {};
		
		if (OnlineClient.isConnected() && OnlineClient.getRoomState() != null)
		{
			var roomState = OnlineClient.getRoomState();
			var roomSecret = OnlineClient.getRoomSecret(true);
			var roomCode = roomSecret;
			var split = roomSecret.indexOf(";");
			if (split != -1) roomCode = roomSecret.substring(0, split);
			p.partyId = roomCode;
			p.joinSecret = roomSecret;
			p.partyPrivacy = DiscordUtil.PARTY_PUBLIC;
			p.state = roomState.isPrivate ? "In a Private Room" : "In a Public Room";
			var count:Int = Online.getPlayerCount();
			p.partySize = count > 1 ? count : 1;
			p.partyMax = 6;
		}
		else
		{
			p.partyId = null;
			p.joinSecret = null;
			p.partyPrivacy = DiscordUtil.PARTY_PRIVATE;
			p.partySize = 0;
			p.partyMax = 0;
			p.state = state;
		}
		
		if (p != null) DiscordUtil.changePresenceAdvanced(p);
	}

	public static function updatePresence()
	{
		if (!Options.discordRPC || !isInitialized) return;
		
		var now = Date.now().getTime();
		if (now - lastUpdate < 2000) return; // Throttle updates
		lastUpdate = now;
		
		updateOnlinePresence();
	}

	inline public static function resetClientID()
	{
		clientID = _defaultID;
	}

	private static function set_clientID(newID:String):String
	{
		var change:Bool = (clientID != newID);
		clientID = newID;

		if (change && isInitialized)
		{
			shutdown();
			initialize();
			updatePresence();
		}
		return newID;
	}

	#if MODS_ALLOWED
	public static function loadModRPC()
	{
		var pack:Dynamic = Mods.getPack();
		if (pack != null && pack.discordRPC != null && pack.discordRPC != clientID)
		{
			clientID = pack.discordRPC;
		}
	}
	#end

	#if LUA_ALLOWED
	public static function addLuaCallbacks(lua:State)
	{
		Lua_helper.add_callback(lua, "changeDiscordPresence", changePresence);
		Lua_helper.add_callback(lua, "changeDiscordClientID", function(?newID:String) {
			if (newID == null) newID = _defaultID;
			clientID = newID;
		});
		Lua_helper.add_callback(lua, "changePresence", changePresence);
	}
	#end
}
#end
#end