package funkin.online;

#if ONLINE_ENABLED

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextFormat;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.assets.Paths;
import haxe.Json;
import lime.system.Clipboard;
import openfl.events.KeyboardEvent;

class ChatBox extends FlxTypedSpriteGroup<FlxSprite> {
	public static var instance:ChatBox = null;
	public static var savedMessages:Array<Dynamic> = [];

	public var focused(default, set):Bool = false;
	public var consumedPause:Bool = false;
	public var onCommand:String->Array<String>->Bool = null;
	var bg:FlxSprite;
	var typeBg:FlxSprite;
	var chatGroup:FlxTypedSpriteGroup<FlxText>;
	var typeText:FlxText;
	var typeHint:FunkinText;
	var chatHeight:Int;
	var targetAlpha:Float = 0;
	var buffer:String = "";
	var prevMouse:Bool = false;

	function set_focused(v:Bool):Bool {
		if (v == focused) return v;
		focused = v;
		if (v) {
			prevMouse = FlxG.mouse.visible;
			FlxG.mouse.visible = true;
		} else {
			FlxG.mouse.visible = prevMouse;
		}
		return v;
	}

	public function new(?camera:FlxCamera, ?onCommand:String->Array<String>->Bool, chatHeight:Int = 400) {
		super();
		instance = this;
		this.onCommand = onCommand;
		this.chatHeight = chatHeight;
		scrollFactor.set(0, 0);

		bg = new FlxSprite(0, 0).makeGraphic(600, chatHeight, FlxColor.BLACK);
		bg.alpha = 0.55;
		add(bg);

		typeBg = new FlxSprite(0, FlxG.height - 30).makeGraphic(600, 30, FlxColor.BLACK);
		typeBg.alpha = 0.5;
		add(typeBg);

		typeHint = new FunkinText(4, FlxG.height - 26, 0, Online.tr("chat.open", "(Press TAB to open chat!)"), 16, false);
		typeHint.alpha = 0.7;
		add(typeHint);

		typeText = new FunkinText(4, FlxG.height - 26, 0, "", 16, false);
		add(typeText);

		chatGroup = new FlxTypedSpriteGroup<FlxText>();
		add(chatGroup);

		for (msg in savedMessages) addMessage(msg, true);
		if (chatGroup.length == 0) addMessage(Online.tr("chat.hint", "See /help for the list of commands!"), true);

		if (camera != null) cameras = [camera];

		Online.onMessage("log", function(msg) addMessage(msg));
		Online.onMessage("chat", function(msg) addMessage(msg));
		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
	}

	public static function addMessage(raw:Dynamic, ?noSave:Bool = false) {
		var data = parseLog(raw);
		if (noSave != true) {
			savedMessages.push({content: data.content, hue: data.hue});
			if (savedMessages.length > 40) savedMessages.shift();
		}
		if (instance == null) return;
		instance.spawnMessage(data.content, data.hue);
	}

	static function applyLineFormat(line:ChatLine) {
		if (line == null || line.rawContent == null) return;
		var formatted = OnlineAuth.formatChatLine(line.rawContent);
		if (line.text != formatted.text) line.text = formatted.text;
		line.clearFormats();
		var baseColor:FlxColor = line.rawHue != null ? FlxColor.fromHSL(line.rawHue, 1.0, 0.8) : FlxColor.WHITE;
		line.color = baseColor;
		if (formatted.nameEnd > 0 && formatted.roleColor != null && formatted.roleColor != "") {
			var roleColor:Null<FlxColor> = FlxColor.fromString(formatted.roleColor);
			if (roleColor != null) line.addFormat(new FlxTextFormat(roleColor), 0, formatted.nameEnd);
		}
	}

	public static function refreshNames() {
		if (instance == null || instance.chatGroup == null) return;
		for (msg in instance.chatGroup.members) {
			if (msg == null || !Std.isOfType(msg, ChatLine)) continue;
			applyLineFormat(cast msg);
		}
	}

	static function parseLog(raw:Dynamic):{content:String, hue:Null<Float>} {
		if (raw == null) return {content: "", hue: null};
		try {
			var p:Dynamic = (raw is String) ? Json.parse(cast raw) : raw;
			if (p != null && p.content != null)
				return {content: Std.string(p.content), hue: p.hue != null ? cast p.hue : null};
		} catch (_:Dynamic) {}
		return {content: Std.string(raw), hue: null};
	}

	function spawnMessage(content:String, hue:Null<Float>) {
		var color:FlxColor = hue != null ? FlxColor.fromHSL(hue, 1.0, 0.8) : FlxColor.WHITE;
		var msg = new ChatLine(8, 0, 590, OnlineAuth.formatChatContent(content));
		msg.rawContent = content;
		msg.rawHue = hue;
		msg.setFormat(Paths.font("vcr.ttf"), 16, color, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		applyLineFormat(msg);
		chatGroup.insert(0, msg);
		while (chatGroup.length > 22) chatGroup.remove(chatGroup.members[chatGroup.length - 1], true);
		targetAlpha = 5;
	}

	public static function clearLogs() {
		savedMessages = [];
		if (instance != null && instance.chatGroup != null) instance.chatGroup.clear();
	}

	function onKeyDown(e:KeyboardEvent) {
		if (!focused) return;
		var keyCode = e.keyCode;
		if (keyCode == 13) { // enter
			consumedPause = true;
			sendBuffer();
			return;
		}
		if (keyCode == 27) { // escape
			focused = false;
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
			buffer += String.fromCharCode(e.charCode);
			if (buffer.length > 180) buffer = buffer.substr(0, 180);
			updateTexts();
		}
	}

	function sendBuffer() {
		var text = StringTools.trim(buffer);
		buffer = "";
		updateTexts();
		if (text == "") return;
		if (StringTools.startsWith(text, "/")) {
			var parts = text.substr(1).split(" ");
			var cmd = parts.shift();
			if (onCommand != null && onCommand(cmd, parts)) {
				if (FlxG.state is funkin.game.PlayState) focused = false;
				return;
			}
		}
		OnlineClient.sendChat(text);
		if (FlxG.state is funkin.game.PlayState) focused = false;
	}

	function updateTexts() {
		typeText.text = focused ? buffer : "";
		typeHint.visible = focused ? buffer.length == 0 : true;
		if (focused) typeHint.text = Online.tr("chat.type", "(Type a message, ENTER to send, ESC to cancel)");
		else typeHint.text = Online.tr("chat.open", "(Press TAB to open chat!)");
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if (FlxG.keys.justPressed.TAB) {
			focused = !focused;
			updateTexts();
		}

		typeBg.scale.x = focused ? FlxG.width / 600 : 1;
		typeBg.updateHitbox();
		typeBg.alpha = focused ? 0.75 : 0.45;
		typeHint.alpha = focused ? 0.85 : 0.55;
		typeText.alpha = 0.95;

		var y:Float = FlxG.height - 36;
		var topY:Float = y;
		for (i in 0...chatGroup.length) {
			var msg = chatGroup.members[i];
			if (msg == null) continue;
			y -= msg.height + 3;
			msg.y = y;
			if (i == 0) {
				msg.visible = true;
				msg.alpha = focused ? 1 : Math.max(0, Math.min(1, targetAlpha / 5));
				if (msg.visible) topY = Math.min(topY, msg.y);
			} else {
				msg.visible = focused;
				msg.alpha = focused ? 0.9 : 0;
				if (msg.visible) topY = Math.min(topY, msg.y);
			}
		}

		var bgVisible:Bool = focused || (chatGroup.length > 0 && targetAlpha > 0);
		bg.visible = bgVisible;
		if (bgVisible) {
			var bgY:Float = Math.max(0, topY - 6);
			var bgHeight:Int = Std.int(FlxG.height - bgY);
			if (bgHeight < 1) bgHeight = 1;
			if (bg.frameHeight != bgHeight) {
				bg.makeGraphic(600, bgHeight, FlxColor.BLACK);
				bg.updateHitbox();
			}
			bg.x = 0;
			bg.y = bgY;
			bg.alpha = focused ? 0.55 : 0.45;
		}

		if (!focused && targetAlpha > 0) targetAlpha -= elapsed;
		updateTexts();
	}

	override function destroy() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		if (focused) FlxG.mouse.visible = prevMouse;
		if (instance == this) instance = null;
		super.destroy();
	}
}

private class ChatLine extends FlxText {
	public var rawContent:String = "";
	public var rawHue:Null<Float> = null;
}
#end
