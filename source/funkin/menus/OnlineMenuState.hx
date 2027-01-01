package funkin.menus;

#if ONLINE_ENABLED

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatState;
import funkin.backend.assets.Paths;
import funkin.backend.utils.CoolUtil;
import funkin.online.Alert;
import funkin.online.LoadingScreen;
import funkin.online.Online;
import funkin.online.OnlineClient;
import funkin.options.Options;
import lime.system.Clipboard;
import openfl.events.KeyboardEvent;

class OnlineMenuState extends MusicBeatState {
	var items:FlxTypedSpriteGroup<FlxText>;
	var itms:Array<String> = ["JOIN", "HOST", "FIND", "OPTIONS"];
	static var curSelected:Int = 0;
	var itemDesc:FunkinText;
	var playersOnline:FunkinText;
	var availableRooms:FunkinText;
	var frontMessage:FunkinText;
	var credit:FunkinText;
	var selectLine:FlxSprite;
	var descBox:FlxSprite;
	var discord:FlxSprite;
	var github:FlxSprite;
	var twitter:FlxSprite;
	var bsky:FlxSprite;

	var inputWait:Bool = false;
	var daCoomCode:String = "";
	var daRoomName:String = "";
	var disableInput:Bool = false;
	var _autoHost:Bool = false;
	var _autoRoom:String = null;
	var lastHoveredIcon:FlxSprite = null;

	public function new(?autoHost:Bool = false, ?autoRoom:String = null) {
		super();
		_autoHost = autoHost;
		_autoRoom = autoRoom;
		if (autoRoom != null) daCoomCode = autoRoom;
	}

	function onRoomJoin(err:Dynamic) {
		LoadingScreen.toggle(false);
		if (err != null) {
			disableInput = false;
			Alert.alert(Online.tr("menu.alertConnect", "Couldn't connect!"), Std.string(err));
			return;
		}
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		FlxG.switchState(new OnlineRoomState());
	}

	function getItemLabel(item:String):String {
		return switch (item) {
			case "JOIN": Online.tr("menu.join", "JOIN");
			case "HOST": Online.tr("menu.host", "HOST");
			case "FIND": Online.tr("menu.find", "FIND");
			case "OPTIONS": Online.tr("menu.options", "OPTIONS");
			default: item;
		}
	}

	function getItemName(item:String):String {
		if (curSelected == 0 && item == "JOIN" && inputWait)
			return Online.tr("menu.joinCode", "JOIN CODE: {0}", [daCoomCode]);
		if (curSelected == 1 && item == "HOST" && inputWait)
			return Online.tr("menu.hostName", "ROOM NAME: {0}", [daRoomName]);
		return getItemLabel(item);
	}

	override function create() {
		super.create();
		OnlineClient.init();
		Online.clearListeners();
		LoadingScreen.toggle(false);
		FlxG.mouse.visible = true;

		if (Online.isConnected()) {
			disableInput = true;
			return;
		}

		var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xff2b2b2b;
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		var lines = new FlxSprite().loadGraphic(Paths.image('coolLines'));
		lines.updateHitbox();
		lines.screenCenter();
		add(lines);

		selectLine = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		selectLine.alpha = 0.3;
		add(selectLine);

		descBox = new FlxSprite(0, FlxG.height - 125).makeGraphic(1, 1, FlxColor.BLACK);
		descBox.alpha = 0.4;
		add(descBox);

		items = new FlxTypedSpriteGroup<FlxText>();
		var prevText:FlxText = null;
		for (i in 0...itms.length) {
			var text = new FlxText(0, 0, 0, getItemName(itms[i]));
			if (prevText != null) text.y = prevText.y + prevText.height;
			text.ID = i;
			text.setFormat(Paths.font("vcr.ttf"), 40, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			text.alpha = 0.8;
			items.add(prevText = text);
		}
		items.screenCenter(Y);
		add(items);

		discord = makeIcon('online_discord', 30, FlxG.height - 100);
		github = makeIcon('online_github', discord.x + discord.width + 20, FlxG.height - 100);
		twitter = makeIcon('online_twitter', github.x + github.width + 20, FlxG.height - 100);
		bsky = makeIcon('online_bsky', twitter.x + twitter.width + 20, FlxG.height - 100);
		bsky.visible = false;

		itemDesc = new FunkinText(0, FlxG.height - 160, 0, "", 25);
		itemDesc.alignment = CENTER;
		itemDesc.screenCenter(X);
		add(itemDesc);

		playersOnline = new FunkinText(0, 85, 0, Online.tr("menu.fetching", "Fetching..."), 20);
		playersOnline.alpha = 0.7;
		playersOnline.screenCenter(X);
		add(playersOnline);

		availableRooms = new FunkinText(0, 115, 0, "", 16);
		availableRooms.alpha = 0.6;
		availableRooms.screenCenter(X);
		add(availableRooms);

		frontMessage = new FunkinText(0, FlxG.height - 30, 500, "", 16);
		frontMessage.alpha = 0.5;
		add(frontMessage);

		credit = new FunkinText(0, 0, 0, 'Codename Online By Zack Everett', 16);
		credit.alpha = 0.3;
		credit.screenCenter(X);
		credit.y = FlxG.height - credit.height - 4;
		add(credit);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		changeSelection(0);
		CoolUtil.playMenuSong();

		OnlineClient.fetchFront(function(data:Dynamic) {
			if (FlxG.state != this) return;
			if (data == null) {
				playersOnline.text = Online.tr("menu.networkOffline", "NETWORK OFFLINE");
				availableRooms.text = "";
			} else {
				playersOnline.text = Online.tr("menu.playersOnline", "Players Online: {0}", [Std.int(data.online)]);
				availableRooms.text = Online.tr("menu.availableRooms", "Available Rooms: {0}", [Std.int(data.rooms)]);
				frontMessage.text = data.sez == null ? "" : Std.string(data.sez);
			}
			playersOnline.screenCenter(X);
			availableRooms.screenCenter(X);
		});

		if (_autoRoom != null && _autoRoom != "") {
			disableInput = true;
			LoadingScreen.toggle(true);
			OnlineClient.joinRoom(_autoRoom, onRoomJoin);
		} else if (_autoHost) {
			disableInput = true;
			LoadingScreen.toggle(true);
			OnlineClient.createRoom(onRoomJoin);
		}
	}

	function makeIcon(asset:String, x:Float, y:Float):FlxSprite {
		var spr = new FlxSprite();
		spr.frames = Paths.getFrames(asset);
		spr.animation.addByPrefix('idle', "idle", 24);
		spr.animation.addByPrefix('active', "active", 24);
		spr.animation.play('idle');
		spr.updateHitbox();
		spr.x = x;
		spr.y = y;
		spr.alpha = 0.8;
		add(spr);
		return spr;
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if (Online.isConnected()) {
			FlxG.switchState(new OnlineRoomState());
			return;
		}
		if (disableInput) return;

		for (item in items) {
			item.text = getItemName(itms[item.ID]);
			item.alpha = inputWait ? 0.5 : 0.8;
			if (item.ID == curSelected) {
				item.text = "> " + item.text + " <";
				item.alpha = 1;
			}
			item.screenCenter(X);
		}

		var mouseInItems = FlxG.mouse.y > items.y && FlxG.mouse.y < items.y + items.members.length * 40;
		if (FlxG.mouse.justPressed && inputWait) {
			enterInput();
			return;
		}
		if (FlxG.mouse.justPressedRight && inputWait && Clipboard.text != null)
			daCoomCode += Clipboard.text;

		if (FlxG.mouse.justMoved && !inputWait && mouseInItems) {
			curSelected = Std.int((FlxG.mouse.y - items.y) / 40);
			if (curSelected < 0) curSelected = 0;
			if (curSelected >= itms.length) curSelected = itms.length - 1;
			changeSelection(0);
		}

		// Bottom social icons
		if (!inputWait) updateSocialIcons();

		if (!inputWait) {
			if (controls.UP_P) changeSelection(-1);
			else if (controls.DOWN_P) changeSelection(1);

			if (controls.ACCEPT || (FlxG.mouse.justPressed && mouseInItems)) {
				if (FlxG.mouse.justPressed && mouseInItems) {
					var idx = Std.int((FlxG.mouse.y - items.y) / 40);
					if (idx >= 0 && idx < itms.length && idx != curSelected) {
						curSelected = idx;
						changeSelection(0);
						return;
					}
				}
				doSelect();
			}

			if (controls.BACK || FlxG.keys.justPressed.ESCAPE) {
				FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
				CoolUtil.playMenuSFX(CANCEL);
				FlxG.switchState(new MainMenuState());
			}

			if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.V) {
				daCoomCode = Clipboard.text == null ? "" : Clipboard.text;
				curSelected = 0;
				disableInput = true;
				LoadingScreen.toggle(true);
				OnlineClient.joinRoom(daCoomCode, onRoomJoin);
			}
		}
	}

	function updateSocialIcons() {
		var icons:Array<{spr:FlxSprite, url:String, desc:String}> = [
			{spr: discord, url: "https://discord.gg/juHypjWuNc", desc: Online.tr("social.discord", "Join the Online Discord Server!")},
			{spr: github, url: "https://github.com/Snirozu/Funkin-Psych-Online/wiki", desc: Online.tr("social.github", "Documentation, FAQ and the Source Code!")},
			{spr: twitter, url: "https://twitter.com/PsychOnlineFNF", desc: Online.tr("social.twitter", "Follow the official Online Twitter account!")},
			{spr: bsky, url: "https://bsky.app/profile/funkin.sniro.boo", desc: Online.tr("social.bsky", "Follow the official Online Bluesky account!")}
		];
		for (entry in icons) {
			if (entry.spr == null || !entry.spr.visible) continue;
			if (FlxG.mouse.overlaps(entry.spr)) {
				entry.spr.alpha = 1;
				entry.spr.animation.play("active");
				itemDesc.text = entry.desc;
				itemDesc.screenCenter(X);
				if (FlxG.mouse.justPressed) CoolUtil.openURL(entry.url);
			} else {
				entry.spr.alpha = 0.8;
				entry.spr.animation.play("idle");
			}
		}
	}

	function doSelect() {
		CoolUtil.playMenuSFX(CONFIRM);
		switch (curSelected) {
			case 0:
				inputWait = true;
			case 1:
				inputWait = true;
			case 2:
				disableInput = true;
				FlxG.switchState(new OnlineRoomListState());
			case 3:
				disableInput = true;
				FlxG.switchState(new OnlineOptionsState());
		}
	}

	function changeSelection(diffe:Int) {
		curSelected += diffe;
		if (curSelected >= items.length) curSelected = 0;
		else if (curSelected < 0) curSelected = items.length - 1;

		switch (curSelected) {
			case 0: itemDesc.text = Online.tr("menu.descJoin", "Join a room using a room code");
			case 1: itemDesc.text = Online.tr("menu.descHost", "Creates a room");
			case 2: itemDesc.text = Online.tr("menu.descFind", "Opens a list of all available public rooms");
			case 3: itemDesc.text = Online.tr("menu.descOptions", "Online options (nickname, server)");
		}
		itemDesc.screenCenter(X);
		descBox.scale.set(FlxG.width - 500, (itemDesc.text.split("\n").length + 2) * itemDesc.size);
		descBox.y = itemDesc.y + descBox.scale.y * 0.5 - itemDesc.size;
		descBox.screenCenter(X);
		selectLine.y = items.y + 20 + curSelected * 40;
		selectLine.scale.set(FlxG.width, 40);
		selectLine.screenCenter(X);
		for (item in items) {
			item.text = getItemName(itms[item.ID]);
			item.alpha = inputWait ? 0.5 : 0.8;
			if (item.ID == curSelected) {
				item.text = "> " + item.text + " <";
				item.alpha = 1;
			}
			item.screenCenter(X);
		}
	}

	function onKeyDown(e:KeyboardEvent) {
		if (!inputWait) return;
		var keyCode = e.keyCode;
		if (keyCode == 46) return;
		if (keyCode == 8) {
			if (curSelected == 0 && daCoomCode.length > 0) {
				daCoomCode = daCoomCode.substr(0, daCoomCode.length - 1);
			} else if (curSelected == 1 && daRoomName.length > 0) {
				daRoomName = daRoomName.substr(0, daRoomName.length - 1);
			}
			return;
		}
		if (keyCode == 13) {
			enterInput();
			return;
		}
		if (keyCode == 27) {
			inputWait = false;
			disableInput = false;
			daCoomCode = "";
			daRoomName = "";
			return;
		}
		if (keyCode == 86 && e.ctrlKey && Clipboard.text != null) {
			if (curSelected == 0) daCoomCode += Clipboard.text;
			else if (curSelected == 1) daRoomName += Clipboard.text;
			return;
		}
		if (e.charCode > 0) {
			var newText = String.fromCharCode(e.charCode);
			if (!e.shiftKey) newText = newText.toLowerCase();
			if (newText.length > 0) {
				if (curSelected == 0) daCoomCode += newText;
				else if (curSelected == 1) daRoomName += newText;
			}
		}
	}

	function enterInput() {
		inputWait = false;
		if (curSelected == 0) {
			if (daCoomCode.trim().length > 0) {
				disableInput = true;
				LoadingScreen.toggle(true);
				OnlineClient.joinRoom(daCoomCode.trim(), onRoomJoin);
			}
		} else if (curSelected == 1) {
			if (daRoomName.trim().length > 0) {
				disableInput = true;
				LoadingScreen.toggle(true);
				OnlineClient.createRoom(daRoomName.trim(), onRoomJoin);
			}
		}
	}

	override function destroy() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		super.destroy();
	}
}
#end
