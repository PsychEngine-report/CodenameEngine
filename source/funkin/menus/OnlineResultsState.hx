package funkin.menus;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatState;
import funkin.backend.assets.Paths;
import funkin.backend.utils.CoolUtil;
import funkin.online.ChatBox;
import funkin.online.LobbyCharacter;
import funkin.online.Online;
import funkin.online.OnlineClient;
import funkin.online.schema.Player;

class OnlineResultsState extends MusicBeatState {
	var cam:FlxCamera = new FlxCamera();
	var camHUD:FlxCamera = new FlxCamera();
	var characters:Map<String, LobbyCharacter> = new Map();
	var charactersLayer:FlxTypedGroup<LobbyCharacter> = new FlxTypedGroup();
	var winnerSID:String = null;
	var winnerBfSide:Null<Bool> = null;
	var isTie:Bool = false;
	var win:FlxSprite;
	var lose:FlxSprite;
	var tie:FlxSprite;
	var back:FlxSprite;
	var spotlight:FlxSprite;
	var dim:FlxSprite;
	var titleText:FunkinText;
	var infoText:FunkinText;
	var chatBox:ChatBox;
	var disableInput:Bool = true;
	var camScrollOrigin:Array<Float> = [120, 130];
	var leaving:Bool = false;

	override function create() {
		super.create();
		if (!Online.isConnected()) {
			FlxG.switchState(new OnlineMenuState());
			return;
		}
		FlxG.cameras.reset(cam);
		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.setDefaultDrawTarget(cam, true);
		cam.bgColor.alpha = 0;
		camHUD.bgColor.alpha = 0;
		cam.setScrollBounds(-5000, 5000, -1000, 1020);
		FlxG.mouse.visible = true;
		OnlineClient.init();
		Online.clearListeners();

		var stageFloor = new FlxSprite().loadGraphic(Paths.image('stageFloor'));
		stageFloor.setGraphicSize(Std.int(stageFloor.width * 1.05));
		stageFloor.updateHitbox();
		stageFloor.x = -1390;
		stageFloor.y = 625;
		stageFloor.cameras = [cam];
		add(stageFloor);

		var curtains = new FlxSprite().loadGraphic(Paths.image('curtains'));
		curtains.setGraphicSize(Std.int(curtains.width * 1.1));
		curtains.updateHitbox();
		curtains.x = -1020;
		curtains.y = -310;
		curtains.scrollFactor.set(0.95, 0.85);
		curtains.cameras = [cam];
		add(curtains);

		var lights = new FlxSprite().loadGraphic(Paths.image('lights'));
		lights.setGraphicSize(Std.int(lights.width * 1.1));
		lights.updateHitbox();
		lights.x = -520;
		lights.y = -210;
		lights.angle = 1;
		lights.scrollFactor.set(0.55, 0.7);
		lights.cameras = [cam];
		add(lights);

		cam.scroll.set(camScrollOrigin[0], camScrollOrigin[1]);
		charactersLayer.cameras = [cam];
		add(charactersLayer);

		win = makeJudge("weiner", 0.65);
		lose = makeJudge("loser", 0.6);
		tie = makeJudge("tie", 0.6);
		tie.x = 680;
		tie.y = win.y + 10;
		lose.y = win.y + 10;

		back = new FlxSprite();
		back.frames = Paths.getFrames('backspace');
		back.animation.addByPrefix('idle', "backspace to exit white", 24);
		back.animation.addByPrefix('black', "backspace to exit0", 24);
		back.animation.addByPrefix('press', "backspace PRESSED", 24);
		back.animation.play('idle');
		back.scale.set(0.5, 0.5);
		back.updateHitbox();
		back.x = 30;
		back.y = FlxG.height - back.height - 75;
		back.alpha = 0;
		back.cameras = [camHUD];
		add(back);

		infoText = new FunkinText(0, FlxG.height - 88, FlxG.width, "", 18);
		infoText.alignment = CENTER;
		infoText.cameras = [camHUD];
		add(infoText);

		var state = Online.getRoomState();
		var players:Array<{sid:String, player:Player}> = Online.getPlayers();
		var prevWValue:Null<Float> = null;
		var playersWValue:Map<String, Array<String>> = new Map();
		var sumValueBySide = [0.0, 0.0];
		var playersBySide = [0, 0];
		var winCondition:Int = state.winCondition == null ? 0 : Std.int(cast state.winCondition);

		for (entry in players) {
			var sid = entry.sid;
			var player = entry.player;
			var lc = new LobbyCharacter(player, 6);
			lc.yBoxStepOffset = 0;
			lc.xBoxStepOffset = 390;
			lc.xCharStepOffset = 350;
			lc.profileBoxXOffset = 560;
			lc.profileBoxXOffsetP2 = 240;
			lc.profileBoxYOffset = 300;
			lc.charOffsetX = 100;
			characters.set(sid, lc);
			charactersLayer.add(lc);

			var acc = Online.getPlayerAccuracyPercent(player);
			var desc = Online.tr("results.accuracy", "Accuracy: {0}%", [acc]) + "\n";
			desc += Online.tr("results.score", "Score: {0} - {1}FP", [player.score, player.songPoints]) + "\n";
			desc += Online.tr("results.maxCombo", "Max Combo: {0}", [player.maxCombo]) + "\n";
			desc += Online.tr("results.stats", "Sick: {0}\nGood: {1}\nBad: {2}\nShit: {3}\nMiss: {4}", [player.sicks, player.goods, player.bads, player.shits, player.misses]);
			lc.profileBox.desc.text = desc;
			lc.profileBox.visible = false;
			lc.repos();
			lc.profileBox.updatePositions();

			if (lc.character.hasAnimation('resultsIdle')) lc.character.playAnim('resultsIdle', true);
			else lc.character.playAnim('idle', true);

			var value:Float = switch (winCondition) {
				case 0: acc;
				case 1: cast(player.score, Float);
				case 2: cast(player.misses, Float);
				case 3: cast(player.songPoints, Float);
				default: cast(player.maxCombo, Float);
			};
			if (state.teamMode) {
				sumValueBySide[player.bfSide ? 1 : 0] += value;
				playersBySide[player.bfSide ? 1 : 0]++;
			}
			var better = prevWValue == null || (winCondition == 2 ? value <= prevWValue : value >= prevWValue);
			if (better) {
				prevWValue = value;
				winnerSID = sid;
				var arr = playersWValue.get(Std.string(value));
				if (arr == null) playersWValue.set(Std.string(value), arr = []);
				arr.push(sid);
			}
		}

		var topArr = prevWValue == null ? [] : (playersWValue.get(Std.string(prevWValue)) ?? []);
		if (topArr.length >= 2) {
			if (!state.teamMode) isTie = true;
			winnerSID = null;
		}

		if (state.teamMode) {
			if (winnerSID != null && characters.exists(winnerSID))
				characters.get(winnerSID).profileBox.desc.text += "\n" + Online.tr("results.bestSolo", "- BEST SOLO -");
			var avg0 = playersBySide[0] > 0 ? sumValueBySide[0] / playersBySide[0] : 0;
			var avg1 = playersBySide[1] > 0 ? sumValueBySide[1] / playersBySide[1] : 0;
			if (avg0 == avg1 || playersBySide[0] == 0 || playersBySide[1] == 0) {
				isTie = true;
				winnerBfSide = null;
			} else if (winCondition == 2)
				winnerBfSide = avg1 < avg0;
			else
				winnerBfSide = avg1 > avg0;
		}

		var maxOffset:Float = 0;
		for (lc in charactersLayer.members) {
			if (lc == null) continue;
			var ox:Float = lc.player.ox == null ? 0 : cast lc.player.ox;
			if (ox > maxOffset) maxOffset = ox;
			lc.repos();
			lc.profileBox.updatePositions();
		}
		cam.zoom = maxOffset > 1 ? 0.6 : 0.7;

		var condLabel = switch (winCondition) {
			case 0: Online.tr("results.highestAccuracy", "Highest Accuracy");
			case 1: Online.tr("results.highestScore", "Highest Score");
			case 2: Online.tr("results.leastMisses", "Least Misses");
			case 3: Online.tr("results.mostFp", "Most FP");
			default: Online.tr("results.highestCombo", "Highest Combo");
		};
		infoText.text = Online.tr("results.winCondition", "Win condition: {0}", [condLabel]) + "   -   " + Online.tr("results.returnHint", "BACKSPACE / ENTER to return to lobby");

		if (!isTie) {
			if (state.teamMode) {
				var mid = 0.0, count = 0;
				for (lc in charactersLayer.members) if (lc != null && lc.player.bfSide == winnerBfSide) { mid += lc.profileBox.getMidpoint().x; count++; }
				win.x = (count > 0 ? mid / count : FlxG.width / 2) - win.width / 2;
			} else if (characters.exists(winnerSID)) {
				win.x = characters.get(winnerSID).profileBox.getMidpoint().x - win.width / 2;
			}
		}

		dim = new FlxSprite(-FlxG.width, -FlxG.height).makeGraphic(FlxG.width * 3, FlxG.height * 3, FlxColor.BLACK);
		dim.scrollFactor.set(0, 0);
		dim.alpha = 1;
		dim.cameras = [cam];
		add(dim);
		FlxTween.tween(dim, {alpha: 0.15}, 2, {ease: FlxEase.quadInOut});

		spotlight = new FlxSprite(0, 200).loadGraphic(Paths.image('erect/brightLightSmall'));
		spotlight.setGraphicSize(Std.int(spotlight.width * 1.3));
		spotlight.updateHitbox();
		spotlight.alpha = 0.35;
		spotlight.blend = ADD;
		spotlight.visible = false;
		spotlight.cameras = [cam];
		add(spotlight);

		chatBox = new ChatBox(camHUD, null, 300);
		add(chatBox);

		Online.onMessage("charPlay", function(data:Dynamic) {
			if (!(data is Array) || (data:Array<Dynamic>).length < 2) return;
			var arr:Array<Dynamic> = data;
			var sid:String = arr[0];
			var msg:Array<Dynamic> = arr[1];
			var lc = characters.get(sid);
			if (lc != null && msg != null && msg.length > 0 && msg[0] != null)
				lc.playAnim(Std.string(msg[0]), true);
		});

		OnlineClient.sendStatus("Viewing results");
		FlxTween.tween(back, {alpha: 1}, 1, {ease: FlxEase.quartInOut, startDelay: 1.5});
		new FlxTimer().start(0.6, function(_) {
			for (lc in charactersLayer.members) {
				if (lc == null) continue;
				lc.profileBox.visible = true;
				var char = lc.character;
				if (isTie) {
					if (char.hasAnimation('tie')) char.playAnim('tie', true);
					else if (char.hasAnimation('hurt')) char.playAnim('hurt', true);
					else char.playAnim('idle', true);
					continue;
				}
				var won = (!state.teamMode && lc.player.bfSide == (winnerSID == null ? lc.player.bfSide : (characters.exists(winnerSID) && characters.get(winnerSID).player.bfSide)))
					|| (state.teamMode && lc.player.bfSide == winnerBfSide);
				if (!state.teamMode) won = winnerSID != null && lc == characters.get(winnerSID);
				if (won) {
					if (char.hasAnimation('win')) char.playAnim('win', true);
					else if (char.hasAnimation('hey')) char.playAnim('hey', true);
					else char.playAnim('idle', true);
				} else {
					if (char.hasAnimation('lose')) char.playAnim('lose', true);
					else if (char.hasAnimation('hurt')) char.playAnim('hurt', true);
					else char.playAnim('idle', true);
				}
			}
			if (isTie) FlxTween.tween(tie, {alpha: 1}, 0.5, {ease: FlxEase.quadInOut});
			else {
				FlxTween.tween(win, {alpha: 1}, 0.5, {ease: FlxEase.quadInOut});
				if (!state.teamMode && characters.exists(winnerSID)) {
					spotlight.x = characters.get(winnerSID).profileBox.getMidpoint().x - spotlight.width / 2;
					spotlight.visible = true;
				}
			}
		});
		new FlxTimer().start(2.2, function(_) disableInput = false);
	}

	function makeJudge(anim:String, scale:Float):FlxSprite {
		var s = new FlxSprite();
		s.frames = Paths.getFrames('onlineJudges');
		s.animation.addByPrefix('idle', anim, 24);
		s.animation.play('idle');
		s.scale.set(scale, scale);
		s.updateHitbox();
		s.y = -20;
		s.alpha = 0;
		s.cameras = [cam];
		add(s);
		return s;
	}

	function leaveResults() {
		if (leaving) return;
		leaving = true;
		CoolUtil.playMenuSFX(CANCEL);
		FlxG.switchState(new OnlineRoomState());
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		cam.scroll.set(
			FlxMath.lerp(cam.scroll.x, camScrollOrigin[0] + (FlxG.mouse.screenX - FlxG.width / 2) * 0.2, elapsed * 2),
			FlxMath.lerp(cam.scroll.y, camScrollOrigin[1] + (FlxG.mouse.screenY - FlxG.height / 2) * 0.05, elapsed * 2)
		);
		if (!Online.isConnected()) {
			leaveResults();
			return;
		}
		for (lc in charactersLayer.members) if (lc != null) lc.profileBox.updatePositions();
		if (chatBox != null && chatBox.focused) return;
		if (!disableInput && controls.TAUNT) {
			var selfLC = characters.get(Online.getSelfSID());
			if (selfLC != null) {
				var altSuffix = FlxG.keys.pressed.ALT ? '-alt' : '';
				selfLC.playAnim('taunt' + altSuffix, true);
				Online.send("charPlay", ['taunt' + altSuffix]);
			}
		}
		if (!disableInput) {
			if (back.animation.curAnim.name != "press") back.animation.play('idle');
			if (controls.BACK || FlxG.keys.justPressed.BACKSPACE || FlxG.keys.justPressed.ENTER || (controls.ACCEPT && !controls.TAUNT)) {
				disableInput = true;
				back.animation.play('press');
				leaveResults();
			}
		} else if (back.animation.curAnim.name != "press") {
			back.animation.play('black');
		}
	}

	override function destroy() {
		Online.clearListeners();
		super.destroy();
	}
}
