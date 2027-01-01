package funkin.menus;

#if ONLINE_ENABLED

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxGroup;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxAxes;
import flixel.util.FlxTimer;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatState;
import funkin.backend.assets.Paths;
import funkin.backend.system.Conductor;
import funkin.backend.utils.CoolUtil;
import funkin.online.Alert;
import funkin.online.ChatBox;
import funkin.online.LeavePie;
import funkin.online.LobbyCharacter;
import funkin.online.Online;
import funkin.online.OnlineClient;
import funkin.online.schema.Player;
import haxe.crypto.Md5;
import lime.system.Clipboard;
import openfl.Assets;

class OnlineRoomState extends MusicBeatState {
	public static var selectingSong:Bool = false;

	var verifyMod:FlxText;
	var verifyModBg:FlxSprite;
	var roomCodeBg:FlxSprite;
	var roomCode:FlxText;
	var songName:FlxText;
	var songNameBg:FlxSprite;
	var playIcon:FlxSprite;
	var playIconBg:FlxSprite;
	var chatIcon:FlxSprite;
	var chatIconBg:FlxSprite;
	var settingsIcon:FlxSprite;
	var settingsIconBg:FlxSprite;
	var chatBox:ChatBox;
	var leavePie:LeavePie;

	var characters:Map<String, LobbyCharacter> = new Map();
	var charactersLayer:FlxTypedGroup<LobbyCharacter> = new FlxTypedGroup<LobbyCharacter>();
	var curSelected:Int = -1;
	var items:FlxTypedGroup<FlxSprite>;
	var itemTip:FunkinText;
	var itemTipBg:FlxSprite;
	var stageGroup:FlxGroup;

	var cum:FlxCamera = new FlxCamera();
	var camHUD:FlxCamera = new FlxCamera();
	var groupHUD:FlxGroup;

	var revealTimer:FlxTimer;
	var optionShake:FlxTween;
	var funnyMode:Int = 1;
	var targetCamTween:FlxTween;
	var targetCamScrollTween:FlxTween;
	var targetCamZoom:Float = 0.57;
	var targetCamX:Float = 150;
	var targetCamY:Float = 120;
	var _textsInit:Bool = false;
	var updateTimer:Float = 1.0;
	var lastFocused:Bool = false;
	var leaving:Bool = false;
	var playerHold:Bool = false;
	var autoSongPending:Bool = false;
	var autoSong:String = null;
	var autoDiff:String = null;
	var autoStartTimer:Float = 0;
	var autoStartDone:Bool = false;

	var TEXT_BG_COLOR:Int = 0x8A000000;

	public function new() {
		super();
	}

	function set_funnyMode(v:Int):Int {
		funnyMode = v;
		switch (funnyMode) {
			case 0: targetCamZoom = 0.65; targetCamX = 200; targetCamY = 120;
			case 1: targetCamZoom = 0.57; targetCamX = 150; targetCamY = 120;
			case 2: targetCamZoom = 0.45; targetCamX = 50; targetCamY = 180;
			case 3: targetCamZoom = 0.34; targetCamX = 50; targetCamY = 250;
		}
		startCamTween();
		return funnyMode;
	}

	function startCamTween() {
		if (targetCamTween != null) targetCamTween.cancel();
		targetCamTween = FlxTween.tween(cum, {zoom: targetCamZoom}, 1, {ease: FlxEase.quadOut});
		if (targetCamScrollTween != null) targetCamScrollTween.cancel();
		targetCamScrollTween = FlxTween.tween(cum.scroll, {x: targetCamX, y: targetCamY}, 1, {ease: FlxEase.quadOut});
	}

	override function create() {
		super.create();
		OnlineClient.init();
		if (!Online.isConnected()) {
			FlxG.switchState(new OnlineMenuState());
			return;
		}
		selectingSong = false;
		Online.clearListeners();
		FlxG.mouse.visible = true;

		FlxG.cameras.reset(cum);
		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.setDefaultDrawTarget(cum, true);
		camHUD.bgColor.alpha = 0;
		cum.scroll.set(200, 130);
		cum.zoom = 0.5;

		stageGroup = new FlxGroup();
		stageGroup.cameras = [cum];
		add(stageGroup);
		addStageSpr('lobby/sky', -1585, -526, 1);
		addStageSpr('lobby/city', -1399, -100, 0.9);
		addStageSpr('lobby/window', -1131, 69, 0.9);
		addStageSpr('lobby/behindTrain', -94, -42, 1);
		addStageSpr('lobby/street', -1268, -44, 1);

		add(charactersLayer);

		groupHUD = new FlxGroup();
		groupHUD.cameras = [camHUD];

		chatBox = new ChatBox(camHUD, function(cmd:String, args:Array<String>):Bool {
			switch (cmd) {
				case "pa":
					if (args[0] != null && args[0].trim() != "") playerAnim(args[0]);
					else ChatBox.addMessage("> Please enter the animation name! /pa <anim>");
					return true;
				case "help":
					ChatBox.addMessage("> Room Commands: /pa <anim>, /help");
					return true;
			}
			return false;
		}, 400);
		groupHUD.add(chatBox);

		items = new FlxTypedGroup<FlxSprite>();
		settingsIconBg = makeBg(FlxG.width - 120, FlxG.height - 120);
		groupHUD.add(settingsIconBg);
		settingsIcon = makeIcon('online_settings', "settings", settingsIconBg, 0);
		items.add(settingsIcon);

		chatIconBg = makeBg(settingsIconBg.x - 120, settingsIconBg.y);
		groupHUD.add(chatIconBg);
		chatIcon = makeIcon('online_chat', "chat", chatIconBg, 1);
		items.add(chatIcon);

		playIconBg = makeBg(chatIconBg.x - 120, chatIconBg.y);
		groupHUD.add(playIconBg);
		playIcon = makeIcon('online_play', "play", playIconBg, 2);
		items.add(playIcon);

		roomCode = new FlxText(0, 0, 0, Online.tr("room.roomCode", "Room Code: {0}", ["????"]));
		roomCode.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		roomCodeBg = new FlxSprite().makeGraphic(1, 1, TEXT_BG_COLOR);
		groupHUD.add(roomCodeBg);
		groupHUD.add(roomCode);
		roomCode.ID = 3;
		items.add(roomCode);

		songName = new FlxText(0, 0, 0, Online.tr("room.selectedSong", "Selected Song: {0}", ["????"]));
		songName.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		songNameBg = new FlxSprite().makeGraphic(1, 1, TEXT_BG_COLOR);
		groupHUD.add(songNameBg);
		groupHUD.add(songName);
		songName.ID = 4;
		items.add(songName);

		verifyMod = new FlxText(0, 0, 0, "...");
		verifyMod.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		verifyModBg = new FlxSprite().makeGraphic(1, 1, TEXT_BG_COLOR);
		groupHUD.add(verifyModBg);
		groupHUD.add(verifyMod);
		verifyMod.ID = 5;
		items.add(verifyMod);

		itemTip = new FunkinText(0, 0, 0, "", 18);
		itemTipBg = new FlxSprite(-1000).makeGraphic(1, 1, TEXT_BG_COLOR);
		groupHUD.add(itemTipBg);
		groupHUD.add(itemTip);

		add(groupHUD);
		groupHUD.add(leavePie = new LeavePie(leaveToMenu));
		leavePie.cameras = [camHUD];

		updateTexts(true);
		FlxG.mouse.visible = true;

		Online.onMessage("charPlay", function(data:Dynamic) {
			if (!(data is Array) || (data:Array<Dynamic>).length < 2) return;
			var arr:Array<Dynamic> = data;
			var sid:String = arr[0];
			var msg:Array<Dynamic> = arr[1];
			if (msg != null && msg.length > 0 && msg[0] != null) playerAnim(Std.string(msg[0]), sid);
		});

		if (funkin.backend.system.Main.onlineSong != null) {
			autoSong = funkin.backend.system.Main.onlineSong;
			autoDiff = funkin.backend.system.Main.onlineDifficulty ?? funkin.backend.system.Flags.DEFAULT_DIFFICULTY;
			autoSongPending = Online.hasPerms();
		}

		OnlineClient.sendStatus("In the Lobby");
	}

	function leaveToMenu() {
		if (leaving) return;
		leaving = true;
		OnlineClient.leave("Left the room");
		FlxG.switchState(new OnlineMenuState());
	}

	function addStageSpr(image:String, x:Float, y:Float, scroll:Float) {
		var spr = new FlxSprite(x, y).loadGraphic(Paths.image(image));
		spr.antialiasing = true;
		spr.scrollFactor.set(scroll, 1);
		stageGroup.add(spr);
	}

	function makeBg(x:Float, y:Float):FlxSprite {
		var bg = new FlxSprite(x, y).makeGraphic(100, 100, TEXT_BG_COLOR);
		bg.updateHitbox();
		return bg;
	}

	function makeIcon(asset:String, prefix:String, bg:FlxSprite, id:Int):FlxSprite {
		var icon = new FlxSprite(bg.x, bg.y);
		icon.frames = Paths.getFrames(asset);
		icon.animation.addByPrefix('idle', prefix, 24);
		icon.animation.play('idle');
		icon.updateHitbox();
		icon.x = bg.x + bg.width / 2 - icon.width / 2;
		icon.y = bg.y + bg.height / 2 - icon.height / 2;
		icon.ID = id;
		groupHUD.add(icon);
		return icon;
	}

	override function openSubState(obj:FlxSubState) {
		obj.cameras = [camHUD];
		super.openSubState(obj);
	}

	override function closeSubState() {
		super.closeSubState();
		OnlineClient.sendStatus("In the Lobby");
	}

	function getSelfPlayer():Player return Online.getSelf();
	function getCharacterSelf():LobbyCharacter {
		var sid = Online.getSelfSID();
		return characters.get(sid);
	}

	function playerAnim(anim:String, ?sid:String) {
		if (FlxG.state != this) return;
		var lc = characters.get(sid ?? Online.getSelfSID());
		if (lc == null || lc.character == null) return;
		lc.playAnim(anim, true);
		if (anim.endsWith("miss"))
			FlxG.sound.play(Paths.sound('missnote' + FlxG.random.int(1, 3)), 0.25);
		if (sid == null) Online.send("charPlay", [anim]);
	}

	override function update(elapsed:Float) {
		if (!Online.isConnected()) {
			if (!leaving) leaveToMenu();
			return;
		}
		var self = getSelfPlayer();
		if (self == null) {
			if (FlxG.keys.justPressed.ESCAPE) leaveToMenu();
			return;
		}
		super.update(elapsed);

		if (lastFocused != (chatBox.focused)) {
			OnlineClient.sendStatus(chatBox.focused ? "Typing..." : "In the Lobby");
			lastFocused = chatBox.focused;
		}
		updateTimer -= elapsed;
		if (updateTimer <= 0) {
			updateTimer = 5;
			OnlineClient.sendStatus(chatBox.focused ? "Typing..." : "In the Lobby");
		}

		var state = Online.getRoomState();
		if (autoSongPending && Online.hasPerms() && (state.folder == null || state.folder == "")) {
			autoSongPending = false;
			OnlineClient.sendSetSong(autoSong, autoDiff);
			autoStartTimer = 1.5;
		}
		if (funkin.backend.system.Main.onlineAutoStart && !autoStartDone && !autoSongPending && autoSong != null && state.folder == autoSong && self.hasSong) {
			autoStartTimer -= elapsed;
			if (autoStartTimer <= 0) {
				autoStartDone = true;
				Online.send("startGame");
			}
		}

		for (item in items) {
			if (curSelected == item.ID) {
				if (item == settingsIcon) item.angle += 20 * elapsed;
				else if (item == chatIcon) item.angle = FlxMath.lerp(item.angle, 20, elapsed * 5);
				if (item == playIcon) {
					var sc = self.hasSong ? 1.2 : 1.05;
					item.scale.set(FlxMath.lerp(item.scale.x, sc, elapsed * 10), FlxMath.lerp(item.scale.y, sc, elapsed * 10));
				} else {
					item.scale.set(FlxMath.lerp(item.scale.x, 1.1, elapsed * 10), FlxMath.lerp(item.scale.y, 1.1, elapsed * 10));
				}
			} else {
				item.angle = FlxMath.lerp(item.angle, 0, elapsed * 5);
				item.scale.set(FlxMath.lerp(item.scale.x, 1, elapsed * 10), FlxMath.lerp(item.scale.y, 1, elapsed * 10));
			}
		}
		playIcon.alpha = self.hasSong ? 1 : 0.5;

		if (!chatBox.focused) {
			if (FlxG.mouse.justMoved) {
				if (FlxG.mouse.overlaps(settingsIconBg, camHUD)) curSelected = settingsIcon.ID;
				else if (FlxG.mouse.overlaps(chatIconBg, camHUD)) curSelected = chatIcon.ID;
				else if (FlxG.mouse.overlaps(playIconBg, camHUD)) curSelected = playIcon.ID;
				else if (FlxG.mouse.overlaps(roomCodeBg, camHUD)) curSelected = roomCode.ID;
				else if (FlxG.mouse.overlaps(songNameBg, camHUD)) curSelected = songName.ID;
				else if (FlxG.mouse.overlaps(verifyModBg, camHUD)) curSelected = verifyMod.ID;
				else curSelected = -1;
			}

			var held = controls.NOTE_LEFT || controls.NOTE_DOWN || controls.NOTE_UP || controls.NOTE_RIGHT;
			if (held != playerHold) {
				playerHold = held;
				Online.send("noteHold", held);
			}

			if (FlxG.keys.pressed.ALT) {
				var suffix = FlxG.keys.pressed.CONTROL ? "miss" : "";
				if (controls.NOTE_LEFT_P) playerAnim('singLEFT$suffix');
				if (controls.NOTE_RIGHT_P) playerAnim('singRIGHT$suffix');
				if (controls.NOTE_UP_P) playerAnim('singUP$suffix');
				if (controls.NOTE_DOWN_P) playerAnim('singDOWN$suffix');
				if (controls.TAUNT) {
					var altSuffix = FlxG.keys.pressed.SHIFT ? '-alt' : '';
					playerAnim('taunt' + altSuffix);
				}
			} else {
				if (controls.LEFT_P || controls.UP_P) changeSelection(1);
				if (controls.RIGHT_P || controls.DOWN_P) changeSelection(-1);

				if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.C) {
					Clipboard.text = Online.getRoomSecret(true);
					Alert.alert(Online.tr("room.codeCopied", "Room code copied!"));
				}
				if (FlxG.keys.justPressed.SHIFT) {
					openSubState(new OnlineRoomSettingsSubstate());
				}
				if (((!FlxG.keys.pressed.ALT && controls.ACCEPT) || FlxG.mouse.justPressed) && curSelected >= 0)
					selectItem(curSelected);
			}
		}

		syncCharacters();
		updateTexts();

		if (FlxG.sound.music != null)
			Conductor.songPosition = FlxG.sound.music.time;
	}

	function changeSelection(d:Int) {
		curSelected = FlxMath.wrap(curSelected + d, 0, items.length - 1);
		CoolUtil.playMenuSFX(SCROLL, 0.7);
	}

	function selectItem(id:Int) {
		CoolUtil.playMenuSFX(CONFIRM);
		switch (id) {
			case 0:
				openSubState(new OnlineRoomSettingsSubstate());
			case 1:
				chatBox.focused = true;
			case 2:
				var self = getSelfPlayer();
				if (self == null) return;
				if (!self.hasSong && Online.getRoomState().folder != "") {
					if (!OnlineClient.verifyCurrentChart()) {
						Alert.alert(Online.tr("room.songNotFound", "Song not found!"), Online.tr("room.songNotFoundDesc", "You don't have the current song/mod!"));
						shake(playIcon);
					}
				} else if (self.hasSong) {
					Online.send("startGame");
				} else {
					if (Online.getRoomState().folder == "")
						Alert.alert(Online.tr("room.songNotSelected", "Song isn't selected!"));
					else
						Alert.alert(Online.tr("room.noSongMod", "You don't have the current song/mod!"));
					shake(playIcon);
				}
			case 3:
				roomCode.text = Online.tr("room.roomCode", "Room Code: {0}", [Online.getRoomSecret()]);
				updateTextPositions();
				if (revealTimer != null) revealTimer.cancel();
				revealTimer = new FlxTimer().start(10, function(_) {
					roomCode.text = Online.tr("room.roomCode", "Room Code: {0}", ["????"]);
					updateTextPositions();
				});
				Clipboard.text = Online.getRoomSecret(true);
				Alert.alert(Online.tr("room.codeCopied", "Room code copied!"));
			case 4:
				if (Online.hasPerms() || Online.getRoomState().allPlayersChoose) {
					selectingSong = true;
					FlxG.switchState(new FreeplayState());
				} else {
					Alert.alert(Online.tr("room.onlyHost", "Only the host can do that!"));
					shake(songName);
				}
			case 5:
				var state = Online.getRoomState();
				if (state.folder == "")
					Alert.alert(Online.tr("room.songNotSelected", "Song isn't selected!"));
				else if (state.modDir != "" && (funkin.backend.assets.ModsFolder.currentModFolder ?? "") != state.modDir)
					Alert.alert(Online.tr("room.modMissingTitle", "Mod missing!"), Online.tr("room.modMissingDesc", "Expected mod \"{0}\" to be loaded.", [state.modDir]));
				else if (getSelfPlayer().hasSong)
					Alert.alert(Online.tr("room.alreadyInstalled", "You already have this song installed!"));
				else if (!OnlineClient.verifyCurrentChart())
					Alert.alert(Online.tr("room.songNotFound", "Song not found!"), Online.tr("room.chartNotFoundDesc", "Couldn't find the selected chart."));
		}
	}

	function shake(spr:FlxSprite) {
		if (optionShake != null) optionShake.cancel();
		optionShake = FlxTween.shake(spr, 0.05, 0.3, FlxAxes.X);
	}

	function syncCharacters() {
		var state = Online.getRoomState();
		if (state == null) return;
		var seen:Map<String, Bool> = new Map();
		for (sid => p in state.players) {
			seen.set(sid, true);
			if (!characters.exists(sid)) {
				var lc = new LobbyCharacter(p);
				characters.set(sid, lc);
				charactersLayer.add(lc);
			} else {
				var lc = characters.get(sid);
				lc.player = p;
				lc.repos();
				lc.updatePlayerText();
			}
		}
		var sids:Array<String> = [for (sid in characters.keys()) sid];
		for (sid in sids) {
			if (!seen.exists(sid)) {
				var lc = characters.get(sid);
				characters.remove(sid);
				charactersLayer.remove(lc, true);
				lc.destroy();
			}
		}
		var maxOffset:Float = 0;
		for (lc in charactersLayer.members) {
			if (lc == null) continue;
			var ox:Float = lc.player.ox == null ? 0 : cast lc.player.ox;
			if (ox > maxOffset) maxOffset = ox;
		}
		var newMode = Std.int(Math.min(3, maxOffset));
		if (newMode != funnyMode) set_funnyMode(newMode);
	}

	function updateTextPositions() {
		roomCode.x = settingsIconBg.x + settingsIconBg.width - roomCode.width;
		roomCode.y = settingsIconBg.y - roomCode.height - 10;
		roomCodeBg.x = roomCode.x;
		roomCodeBg.y = roomCode.y;
		roomCodeBg.scale.set(roomCode.width, roomCode.height);
		roomCodeBg.updateHitbox();

		songName.x = roomCodeBg.x + roomCodeBg.width - songName.width;
		songName.y = roomCodeBg.y - songName.height - 10;
		songNameBg.x = songName.x;
		songNameBg.y = songName.y;
		songNameBg.scale.set(songName.width, songName.height);
		songNameBg.updateHitbox();

		verifyMod.x = songNameBg.x + songNameBg.width - verifyMod.width;
		verifyMod.y = songNameBg.y - verifyMod.height - 10;
		verifyModBg.x = verifyMod.x;
		verifyModBg.y = verifyMod.y;
		verifyModBg.scale.set(verifyMod.width, verifyMod.height);
		verifyModBg.updateHitbox();

		itemTip.x = settingsIconBg.x + settingsIconBg.width - itemTip.width;
		itemTip.y = verifyMod.y - itemTip.height - 20;
		itemTipBg.x = itemTip.x - 5;
		itemTipBg.y = itemTip.y - 5;
		itemTipBg.scale.set(itemTip.width + 10, itemTip.height + 10);
		itemTipBg.updateHitbox();
	}

	function updateTexts(?init:Bool = false) {
		if (init) _textsInit = true;
		if (FlxG.state != this || !_textsInit || !Online.isConnected()) return;
		var self = getSelfPlayer();
		var state = Online.getRoomState();
		if (self == null || state == null) return;

		var daModName = state.modDir ?? "";
		if (daModName.length > 30) daModName = daModName.substr(0, 30) + "...";
		if (daModName == "" || state.folder == "")
			verifyMod.text = Online.tr("room.noMod", "No chosen mod.");
		else if (self.hasSong)
			verifyMod.text = Online.tr("room.mod", "Mod: {0}", [daModName]);
		else
			verifyMod.text = Online.tr("room.modMissing", "No mod named: {0} (not installed)", [daModName]);

		songName.text = Online.tr("room.selectedSong", "Selected Song: {0}", [state.folder == null ? "" : state.folder]);
		if (state.folder == null || state.folder.trim() == "")
			songName.text += " " + Online.tr("room.none", "(None)");
		else if (!self.hasSong)
			songName.text += " " + Online.tr("room.notFound", "(Not found!)");

		updateTextPositions();

		switch (curSelected) {
			case 0:
				itemTip.text = Online.tr("tip.settings", " - SETTINGS - \nOpens server settings.\n\n(Keybind: SHIFT)");
			case 1:
				itemTip.text = Online.tr("tip.chat", " - CHAT - \nOpens chat.\n\n(Keybind: TAB)");
			case 2:
				itemTip.text = Online.tr("tip.play", " - START GAME/READY - \nToggles your READY status.\n\nPlayers also need to have the\ncurrently selected mod installed.");
			case 3:
				itemTip.text = Online.tr("tip.code", " - ROOM CODE - \nUnique code of this room.\n\nACCEPT - Reveals the code and\ncopies it to your clipboard.");
			case 4:
				itemTip.text = Online.tr("tip.song", " - SELECT SONG - \nPick the song/difficulty.\n\n(Only host or 'Let Players Choose')");
			case 5:
				itemTip.text = Online.tr("tip.mod", " - MOD - \nVerifies the selected mod/chart.");
			default:
				itemTip.text = Online.tr("tip.lobby", " - LOBBY - \nUse UI keys or mouse to select.");
		}
		updateTextPositions();
	}

	override function destroy() {
		funkin.online.Online.clearListeners();
		super.destroy();
	}

	override function beatHit(curBeat:Int) {
		super.beatHit(curBeat);
		for (lc in charactersLayer.members) if (lc != null) lc.danceLogic(curBeat);
	}
}
#end
