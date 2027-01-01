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
import funkin.online.Online;
import funkin.online.OnlineClient;
import funkin.options.Options;
import lime.system.Clipboard;
import openfl.events.KeyboardEvent;

class OnlineOptionsState extends MusicBeatState {
	var optionTexts:Array<FunkinText> = [];
	var labels:Array<String> = [];
	var actions:Array<Void->Void> = [];
	var curSelected:Int = 0;

	var editText:FunkinText;
	var helpText:FunkinText;

	// 0 = menu, 1 = nickname, 2 = server, 3 = global message
	var editing:Int = 0;
	var buffer:String = "";
	var nickname:String;
	var server:String;
	var ignoreInputFrame:Bool = false;

	override function create() {
		super.create();
		OnlineClient.init();

		FlxG.mouse.visible = true;
		nickname = Options.onlineNickname;
		server = Options.onlineServer ?? "";

		var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xff2b2b2b;
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);
		var lines = new FlxSprite().loadGraphic(Paths.image('coolLines'));
		lines.updateHitbox();
		lines.screenCenter();
		add(lines);

		var title = new FunkinText(0, 55, FlxG.width, Online.tr("options.title", "OPTIONS"), 40);
		title.alignment = CENTER;
		add(title);

		for (i in 0...4) {
			var text = new FunkinText(0, 190 + i * 56, FlxG.width, "", 28);
			text.alignment = CENTER;
			optionTexts.push(text);
			add(text);
		}

		editText = new FunkinText(0, 290, FlxG.width, "", 30);
		editText.alignment = CENTER;
		editText.visible = false;
		add(editText);

		helpText = new FunkinText(0, FlxG.height - 60, FlxG.width, Online.tr("options.helpMenu", "UP/DOWN select - ENTER confirm - ESC/BACK return"), 16);
		helpText.alignment = CENTER;
		helpText.alpha = 0.7;
		add(helpText);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		updateTexts();
	}

	function buildMenu() {
		labels = [];
		actions = [];

		labels.push(Online.tr("options.nickname", "NICKNAME: {0}", [nickname]));
		actions.push(function() startEdit(1, nickname));

		labels.push(Online.tr("options.server", "SERVER: {0}", [server == "" ? Online.tr("options.serverOfficial", "(official list)") : server]));
		actions.push(function() startEdit(2, server));

		labels.push(Online.tr("options.globalMessage", "GLOBAL MESSAGE"));
		actions.push(function() startEdit(3, ""));

		labels.push(Online.tr("options.back", "BACK"));
		actions.push(back);
		if (curSelected >= labels.length) curSelected = labels.length - 1;
		if (curSelected < 0) curSelected = 0;
	}

	function updateTexts() {
		if (editText == null || helpText == null || optionTexts.length == 0)
			return;
		buildMenu();
		for (i in 0...optionTexts.length) {
			var text = optionTexts[i];
			if (i < labels.length) {
				text.visible = editing == 0;
				text.text = (i == curSelected ? "> " : "") + labels[i] + (i == curSelected ? " <" : "");
				text.alpha = i == curSelected ? 1 : 0.8;
			} else {
				text.visible = false;
			}
		}
		editText.visible = editing != 0;

		if (editing != 0) {
			switch (editing) {
				case 1: editText.text = Online.tr("options.editNickname", "NICKNAME: {0}_", [buffer]);
				case 2: editText.text = Online.tr("options.editServer", "SERVER: {0}_", [buffer]);
				case 3: editText.text = Online.tr("options.editGlobalMessage", "MESSAGE: {0}_", [buffer]);
			}
			helpText.text = Online.tr("options.helpEdit", "ENTER confirm - ESC cancel");
		} else {
			helpText.text = Online.tr("options.helpMenu", "UP/DOWN select - ENTER confirm - ESC/BACK return");
		}
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		updateTexts();
		if (ignoreInputFrame) {
			ignoreInputFrame = false;
			return;
		}
		if (editing != 0) return;
		if (controls.UP_P || FlxG.keys.justPressed.UP) changeSelection(-1);
		if (controls.DOWN_P || FlxG.keys.justPressed.DOWN) changeSelection(1);
		if (controls.BACK || FlxG.keys.justPressed.ESCAPE) {
			back();
			return;
		}
		if (controls.ACCEPT || FlxG.keys.justPressed.ENTER) {
			CoolUtil.playMenuSFX(CONFIRM);
			if (curSelected >= 0 && curSelected < actions.length && actions[curSelected] != null)
				actions[curSelected]();
		}
	}

	function back() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		FlxG.switchState(new OnlineMenuState());
	}

	function changeSelection(d:Int) {
		buildMenu();
		curSelected = FlxMath.wrap(curSelected + d, 0, labels.length - 1);
		CoolUtil.playMenuSFX(SCROLL, 0.7);
	}

	function startEdit(mode:Int, initial:String) {
		editing = mode;
		buffer = initial == null ? "" : initial;
		updateTexts();
	}

	function submitEdit() {
		ignoreInputFrame = true;
		var text = buffer.trim();
		if (editing == 1) {
			var n = text;
			if (n.length < 3) n = "Player";
			if (n.length > 14) n = n.substr(0, 14);
			nickname = n;
			Options.onlineNickname = n;
			Options.save();
			editing = 0;
		} else if (editing == 2) {
			server = text;
			Options.onlineServer = server == "" ? null : server;
			Options.save();
			editing = 0;
		} else if (editing == 3) {
			editing = 0;
			if (text.length > 0) postGlobalMessage(text);
		}
		updateTexts();
	}


	function postGlobalMessage(message:String) {
		OnlineClient.postFrontMessage(message, function(ok:Bool, err:String) {
			if (ok) {
				Alert.alert(
					Online.tr("options.globalMessageSent", "Global message sent!"),
					Online.tr("options.globalMessageSentDesc", "Your message is now visible in the Online Menu.")
				);
			} else {
				Alert.alert(
					Online.tr("options.globalMessageError", "Couldn't send global message!"),
					err != null && err != "" ? err : Online.tr("options.globalMessageErrorDesc", "The server rejected the message or requires an account.")
				);
			}
		});
	}

	function onKeyDown(e:KeyboardEvent) {
		if (editing == 0) return;
		var keyCode = e.keyCode;
		if (keyCode == 13) {
			submitEdit();
			return;
		}
		if (keyCode == 27) {
			ignoreInputFrame = true;
			editing = 0;
			buffer = "";
			updateTexts();
			return;
		}
		if (keyCode == 8) {
			if (buffer.length > 0) buffer = buffer.substr(0, buffer.length - 1);
			updateTexts();
			return;
		}
		if (keyCode == 86 && e.ctrlKey && Clipboard.text != null) {
			buffer += Clipboard.text;
			updateTexts();
			return;
		}
		if (e.charCode > 0) {
			var ch = String.fromCharCode(e.charCode);
			if (editing == 2 && ch == " ") return;
			buffer += ch;
			if (buffer.length > 80) buffer = buffer.substr(0, 80);
			updateTexts();
		}
	}

	override function destroy() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		super.destroy();
	}
}
#end
