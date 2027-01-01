package funkin.menus;

#if ONLINE_ENABLED

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatSubstate;
import funkin.backend.assets.Paths;
import funkin.online.Online;
import lime.system.Clipboard;
import openfl.events.KeyboardEvent;

/**
  * Psych Online email verification code input substate.
  * Used for quick online testing since I don't want to handle everything from zero rn -Zack Everett.
*/
class OnlineVerifyCodeSubstate extends MusicBeatSubstate {
	var onEnter:String->Void;
	var substateTitle:String;
	var code:String = "";
	var inputText:FunkinText;
	var titleText:FunkinText;
	var hintText:FunkinText;
	var submitted:Bool = false;

	public function new(title:String, onEnter:String->Void) {
		super();
		this.onEnter = onEnter;
		this.substateTitle = title;
		this.submitted = false;
		this.code = "";
	}

	override function create() {
		super.create();
		FlxG.mouse.visible = false;

		var bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0.75;
		bg.scrollFactor.set();
		add(bg);

		titleText = new FunkinText(0, FlxG.height / 2 - 170, FlxG.width,
			substateTitle + "\n\n" + Online.tr("verify.instructions", "A verification code may have been sent to your email!\nEnter it below. Check your spam folder if you can't find it."), 22);
		titleText.alignment = CENTER;
		add(titleText);

		inputText = new FunkinText(0, FlxG.height / 2 - 30, FlxG.width, "", 36);
		inputText.alignment = CENTER;
		add(inputText);

		hintText = new FunkinText(0, FlxG.height / 2 + 40, FlxG.width, Online.tr("verify.hint", "ENTER confirm - ESC/BACK cancel"), 16);
		hintText.alignment = CENTER;
		hintText.alpha = 0.7;
		add(hintText);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		updateText();
	}

	function updateText() {
		inputText.text = code + "_";
	}

	function submit() {
		if (submitted) return;
		var text = StringTools.trim(code).toUpperCase();
		if (text.length == 0) return;
		submitted = true;
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		var cb = onEnter;
		close();
		if (cb != null) cb(text);
	}

	function cancel() {
		if (submitted) return;
		submitted = true;
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		close();
	}

	function onKeyDown(e:KeyboardEvent) {
		if (submitted) return;
		var keyCode = e.keyCode;
		if (keyCode == 13) { submit(); return; }
		if (keyCode == 27) { cancel(); return; }
		if (keyCode == 8) {
			if (code.length > 0) code = code.substr(0, code.length - 1);
			updateText();
			return;
		}
		if (keyCode == 86 && e.ctrlKey && Clipboard.text != null) {
			code += StringTools.trim(Clipboard.text).toUpperCase();
			if (code.length > 16) code = code.substr(0, 16);
			updateText();
			return;
		}
		if (e.charCode > 0) {
			var ch = String.fromCharCode(e.charCode);
			if (ch == " " || ch.trim() == "") return;
			code += ch.toUpperCase();
			if (code.length > 16) code = code.substr(0, 16);
			updateText();
		}
	}

	override function destroy() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		super.destroy();
	}
}
#end
