package funkin.online;

#if ONLINE_ENABLED

import openfl.Assets;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.text.TextField;
import openfl.text.TextFormat;
import haxe.Timer;
import lime.app.Application;

class AlertMessage extends Sprite {
	final MAX_WIDTH:Float = 600;
	public var bg:Bitmap;
	var bar:Bitmap;
	var title:TextField;
	var content:TextField;
	var displayTime:Float = 0;
	var life:Float = 0;
	var onClick:Void->Void;
	var lastTick:Float = 0;
	public var dead:Bool = false;

	public function new() {
		super();
		mouseEnabled = true;
		mouseChildren = false;
		bg = new Bitmap(new BitmapData(1, 1, true, 0xFF000000));
		bg.alpha = 0.8;
		addChild(bg);
		bar = new Bitmap(new BitmapData(1, 5, true, 0xFFFFFFFF));
		addChild(bar);

		var fontName = "VCR OSD Mono";
		try { fontName = Assets.getFont('assets/fonts/vcr.ttf').fontName; } catch (_:Dynamic) {}

		title = new TextField();
		title.selectable = false;
		title.multiline = true;
		title.wordWrap = false;
		title.autoSize = openfl.text.TextFieldAutoSize.LEFT;
		title.width = MAX_WIDTH - 20;
		title.defaultTextFormat = new TextFormat(fontName, 18, 0xFFFFFFFF);
		title.antiAliasType = ADVANCED;
		addChild(title);

		content = new TextField();
		content.selectable = false;
		content.multiline = true;
		content.wordWrap = false;
		content.autoSize = openfl.text.TextFieldAutoSize.LEFT;
		content.width = MAX_WIDTH - 20;
		content.defaultTextFormat = new TextFormat(fontName, 15, 0xFFFFFFFF);
		content.antiAliasType = ADVANCED;
		addChild(content);

		addEventListener(MouseEvent.MOUSE_DOWN, function(_) {
			if (onClick != null) onClick();
			kill();
		});
	}

	public function show(titleText:String, ?messageText:String, ?onClick:Void->Void):AlertMessage {
		this.onClick = onClick;
		dead = false;
		removeEventListener(Event.ENTER_FRAME, onFrame);
		addEventListener(Event.ENTER_FRAME, onFrame);
		title.text = wrap(titleText == null ? "" : titleText, 55);
		content.text = wrap(messageText == null ? "" : messageText, 55);
		title.x = content.x = 10;
		title.y = 10;
		content.y = title.y + title.textHeight + 8;
		var msgW:Float = Math.min(MAX_WIDTH, Math.max(1, Math.max(title.textWidth, content.textWidth) + 20));
		var msgH:Float = content.textHeight > 0 ? content.y + content.textHeight + 20 : title.y + title.textHeight + 25;
		bg.scaleX = msgW;
		bg.scaleY = msgH;
		bar.y = msgH - 5;
		bar.scaleX = msgW;

		displayTime = Math.min(5 + (title.text.length + content.text.length) * 0.05, 20);
		life = displayTime;
		alpha = 1;
		lastTick = Timer.stamp();
		return this;
	}

	function wrap(text:String, everyCharacters:Int):String {
		var out = "";
		var line = 0;
		for (part in text.split("\n")) {
			var remaining = part;
			while (remaining.length > everyCharacters) {
				var cut = everyCharacters;
				var sp = remaining.lastIndexOf(" ", cut);
				if (sp > everyCharacters - 10) cut = sp;
				out += remaining.substr(0, cut) + "\n";
				remaining = remaining.substr(cut).ltrim();
				line++;
			}
			out += remaining + "\n";
			line++;
		}
		return StringTools.trim(out);
	}

	function onFrame(e:Event) {
		if (dead) return;
		var now = Timer.stamp();
		var delta = now - lastTick;
		lastTick = now;
		if (delta < 0 || delta > 0.5) delta = 0.016;
		life -= delta;
		alpha = Math.max(0, Math.min(1, life));
		bar.scaleX = bg.scaleX * Math.max(0, life / displayTime);
		if (life <= 0) kill();
	}

	public function kill() {
		if (dead) return;
		dead = true;
		removeEventListener(Event.ENTER_FRAME, onFrame);
		if (parent != null) parent.removeChild(this);
		Alert.trashed.push(this);
	}
}

class Alert extends Sprite {
	static var instance:Alert;
	public static var trashed:Array<AlertMessage> = [];

	public function new() {
		super();
		instance = this;
		mouseEnabled = false;
		addEventListener(Event.ENTER_FRAME, onFrame);
		addEventListener(Event.ADDED_TO_STAGE, function(_) {
			if (stage != null) stage.addEventListener(Event.RESIZE, onResize);
			reposition();
		});
	}

	public static function alert(title:String, ?message:String, ?onClick:Void->Void) {
		if (instance == null) return;
		var msg:AlertMessage = trashed.length > 0 ? trashed.pop() : new AlertMessage();
		instance.addChild(msg.show(title, message, onClick));
	}

	function onResize(_:Event) {
		reposition();
	}

	function onFrame(e:Event) {
		reposition();
	}

	function reposition() {
		var w:Float = stage != null && stage.stageWidth > 0 ? stage.stageWidth : Application.current.window.width;
		var h:Float = stage != null && stage.stageHeight > 0 ? stage.stageHeight : Application.current.window.height;
		var lastY:Float = h - 10;
		for (child in @:privateAccess __children) {
			if (!(child is AlertMessage)) continue;
			var msg:AlertMessage = cast child;
			if (msg.dead) continue;
			msg.x = Math.max(10, w - msg.bg.scaleX - 10);
			lastY -= msg.bg.scaleY;
			msg.y = Math.max(10, lastY);
			lastY -= 10;
		}
	}
}
#end
