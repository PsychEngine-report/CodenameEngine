package funkin.online;

#if ONLINE_ENABLED

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxPieDial;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.assets.Paths;

class LeavePie extends FlxTypedSpriteGroup<FlxSprite> {
	public var pieDial:FlxPieDial;
	var exitTip:FunkinText;
	var fog:FlxSprite;
	var finished:Bool = false;
	public var onComplete:Void->Void;

	public function new(?onComplete:Void->Void) {
		super();
		this.onComplete = onComplete;
		fog = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		fog.alpha = 0;
		fog.scrollFactor.set();
		add(fog);
		pieDial = new FlxPieDial(10, 10, 25, FlxColor.WHITE, 36, FlxPieDialShape.CIRCLE, true, 12);
		pieDial.amount = 0;
		pieDial.replaceColor(FlxColor.BLACK, FlxColor.TRANSPARENT);
		add(pieDial);
		exitTip = new FunkinText(pieDial.x, pieDial.y + 5, 0, "Hold BACK to leave!", 18);
		exitTip.alpha = 0;
		add(exitTip);
		pieDial.x = FlxG.width - pieDial.width - 10;
		exitTip.x = pieDial.x - exitTip.width - 10;
		scrollFactor.set();
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		var chatFocused = ChatBox.instance != null && ChatBox.instance.focused;
		var backPressed = false;
		var st = FlxG.state;
		if (st != null && st is funkin.backend.MusicBeatState) {
			var mstate:funkin.backend.MusicBeatState = cast st;
			if (mstate.controls != null) backPressed = mstate.controls.BACK_HOLD;
		}
		if (st is funkin.game.PlayState && cast(st, funkin.game.PlayState).onlinePaused) backPressed = false;
		if (backPressed && !chatFocused) {
			exitTip.alpha = 1;
			pieDial.amount += elapsed * 2;
			pieDial.visible = true;
			if (!finished && pieDial.amount >= 1.0) {
				finished = true;
				if (onComplete != null) onComplete();
			}
		} else {
			pieDial.amount -= elapsed * 6;
			exitTip.alpha -= elapsed * 3;
		}
		if (pieDial.amount <= 0.03) pieDial.visible = false;
		fog.alpha = pieDial.amount;
	}
}
#end
