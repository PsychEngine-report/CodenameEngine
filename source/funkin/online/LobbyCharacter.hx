package funkin.online;

#if ONLINE_ENABLED

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.assets.Paths;
import funkin.game.Character;
import funkin.online.schema.Player;
import funkin.backend.system.Conductor;

class LobbyCharacter extends FlxTypedSpriteGroup<FlxSprite> {
	public var player:Player;
	public var character:Character;
	public var profileBox:ProfileBox;

	public var profileBoxXOffset:Float = 400;
	public var profileBoxXOffsetP2:Float = 100;
	public var profileBoxYOffset:Float = 50;
	public var xBoxStepOffset:Float = 450;
	public var yBoxStepOffset:Float = 150;
	public var xCharStepOffset:Float = 400;
	public var charOffsetX:Float = 0;
	public var sizeAdd:Int = 12;
	var _bfSide:Bool = false;

	public function new(player:Player, sizeAdd:Int = 12) {
		super();
		this.player = player;
		this.sizeAdd = sizeAdd;
		profileBox = new ProfileBox(player.name, player.verified, 50, sizeAdd);
		profileBox.autoCardHeight = true;
		profileBox.text.text = player.name;
		profileBox.setPosition(0, profileBoxYOffset);
		add(profileBox);

		character = new Character(0, 0, "bf", player.bfSide);
		character.antialiasing = true;
		add(character);
		bringProfileBoxToFront();
		_bfSide = player.bfSide;
		repos();
		updatePlayerText();
	}

	function bringProfileBoxToFront() {
		if (profileBox == null || character == null) return;
		remove(profileBox, true);
		insert(members.indexOf(character) + 1, profileBox);
	}

	public function repos() {
		if (player.bfSide != _bfSide) {
			// recreate on side switch
			remove(character, true);
			character.destroy();
			character = new Character(0, 0, "bf", player.bfSide);
			character.antialiasing = true;
			add(character);
			bringProfileBoxToFront();
			_bfSide = player.bfSide;
		}
		var ox:Float = player.ox == null ? 0 : cast player.ox;

		if (!player.bfSide) {
			character.x = charOffsetX + 200 - ox * xCharStepOffset;
			character.y = 120;
			profileBox.x = profileBoxXOffset - profileBox.width / 2 - ox * xBoxStepOffset;
		} else {
			character.x = charOffsetX + 700 + ox * xCharStepOffset;
			character.y = 120;
			profileBox.x = profileBoxXOffsetP2 + FlxG.width - profileBoxXOffset - profileBox.width / 2 + ox * xBoxStepOffset;
		}
		profileBox.y = 100;
		profileBox.updatePositions();
	}

	public function updatePlayerText() {
		if (profileBox == null) return;
		if (profileBox.user != player.name) profileBox.updateData(player.name, player.verified);
		var ping:Dynamic = player.ping;
		var sb = new StringBuf();
		if (player.verified && player.points != null) sb.add('${player.points}FP\n');
		sb.add('Ping: ${ping}ms\n\n');
		sb.add((player.status == null ? "" : player.status) + "\n");
		sb.add((player.isReady ? "" : "NOT ") + "READY");
		profileBox.text.text = player.name;
		profileBox.desc.text = sb.toString();
		profileBox.updatePositions();
	}

	public function danceLogic(?curBeat:Null<Int>) {
		if (player.isReady || character == null) return;
		var animName = character.getAnimName();
		if (animName == null) return;
		if (curBeat != null) {
			if (curBeat % character.beatInterval == 0 && !animName.startsWith("sing"))
				character.dance();
		} else {
			if (!animName.endsWith("miss") && !character.isMissing && animName.startsWith("sing")
				&& character.lastHit + character.holdTime < Conductor.songPosition)
				character.dance();
		}
	}

	public function playAnim(anim:String, force:Bool = true) {
		if (character != null) character.playAnim(anim, force);
	}
}
#end
