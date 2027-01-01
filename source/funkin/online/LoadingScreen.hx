package funkin.online;

#if ONLINE_ENABLED

import flixel.FlxG;
import funkin.menus.OnlineMenuState;
import haxe.Timer;
import lime.app.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;

class LoadingScreen extends Sprite {
	static var instance:LoadingScreen;
	var bg:Bitmap;
	var dots:Array<Sprite> = [];
	public static var loading:Bool = false;
	public static var loadingTime:Float = 0;
	var targetAlpha:Float = 0;
	var theta:Float = 0;

	public static function toggle(v:Bool) {
		loading = v;
		if (instance == null) return;
		instance.targetAlpha = v ? 1 : 0;
		var w = instance.stage != null && instance.stage.stageWidth > 0 ? instance.stage.stageWidth : Application.current.window.width;
		var h = instance.stage != null && instance.stage.stageHeight > 0 ? instance.stage.stageHeight : Application.current.window.height;
		instance.bg.scaleX = w;
		instance.bg.scaleY = h;
	}

	public function new() {
		super();
		instance = this;
		mouseEnabled = mouseChildren = false;
		alpha = 0;
		bg = new Bitmap(new BitmapData(1, 1, true, 0xFF000000));
		bg.alpha = 0.6;
		addChild(bg);
		for (i in 0...4) {
			var s = new Sprite();
			dots.push(s);
			addChild(s);
		}
		addEventListener(openfl.events.Event.ENTER_FRAME, onFrame);
	}

	function onFrame(e:openfl.events.Event) {
		var delta:Float = 16.6667;
		if (!loading) loadingTime = 0;
		else loadingTime += delta / 1000;
		if (loadingTime >= 20 && OnlineClient.room != null) {
			toggle(false);
			OnlineClient.leave("Timed out!");
			Alert.alert("Timed out!", "Took too long to load the room.");
			FlxG.switchState(new OnlineMenuState());
		}
		alpha += (targetAlpha - alpha) * delta * 0.01;
		if (alpha <= 0.001) return;
		theta += delta * 0.1;
		if (theta > 360) theta = 0;
		var w:Float = stage != null && stage.stageWidth > 0 ? stage.stageWidth : Application.current.window.width;
		var h:Float = stage != null && stage.stageHeight > 0 ? stage.stageHeight : Application.current.window.height;
		for (i in 0...4) {
			var ang = (theta + i * 90) * Math.PI / 180;
			var r = 50 * Math.sin(5 * ang) * Math.cos(ang);
			var y = h / 2 + 50 * Math.sin(5 * ang) * Math.sin(ang);
			var x = w / 2 + 50 * Math.cos(5 * ang) * (i % 2 == 0 ? Math.cos(ang) : Math.sin(ang));
			dots[i].graphics.clear();
			dots[i].graphics.beginFill(0xFCFCFC);
			dots[i].graphics.drawCircle(x, y, 5);
			dots[i].graphics.endFill();
		}
	}
}
#end
