package funkin.menus;

#if ONLINE_ENABLED

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxGroup;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatSubstate;
import funkin.backend.assets.Paths;
import funkin.backend.utils.CoolUtil;
import funkin.online.Alert;
import funkin.online.Online;
import funkin.online.OnlineClient;

class OnlineRoomSettingsSubstate extends MusicBeatSubstate {
	var cam:FlxCamera;
	var root:FlxGroup;
	var options:Array<SettingRow> = [];
	var curSelected:Int = 0;
	var scrollY:Float = 0;
	var mouseSelectTime:Float = 0;
	var titleText:FunkinText;
	var footerText:FunkinText;

	override function create() {
		super.create();
		var state = Online.getRoomState();
		if (state == null) {
			close();
			return;
		}
		FlxG.mouse.visible = true;
		cam = new FlxCamera();
		cam.bgColor.alpha = 0;
		FlxG.cameras.add(cam, false);
		cameras = [cam];

		root = new FlxGroup();
		add(root);

		var bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xD0000000);
		root.add(bg);

		addRow(Online.tr("settings.publicRoom", "Public Room"), Online.tr("settings.publicRoomDesc", "List this room in the FIND tab."), {get: () -> !Online.getRoomState().isPrivate, needsPerms: true},
			(() -> sendPerm("togglePrivate")));
		addRow(Online.tr("settings.networkOnly", "Only Network Players"), Online.tr("settings.networkOnlyDesc", "Only registered network accounts can join."), {get: () -> Online.getRoomState().networkOnly, needsPerms: true},
			(() -> sendPerm("toggleNetworkOnly")));
		addRow(Online.tr("settings.anarchy", "Anarchy Mode"), Online.tr("settings.anarchyDesc", "Gives every player host permissions."), {get: () -> Online.getRoomState().anarchyMode, needsPerms: true},
			(() -> sendPerm("anarchyMode")));
		addRow(Online.tr("settings.letPlayersChoose", "Let Players Choose"), Online.tr("settings.letPlayersChooseDesc", "Lets all players pick the song."), {get: () -> Online.getRoomState().allPlayersChoose, needsPerms: true},
			(() -> sendPerm("togglePlayersCanChoose")));
		addRow(Online.tr("settings.bfSide", "Boyfriend Side"), Online.tr("settings.bfSideDesc", "Play on Boyfriend's side (everyone can toggle)."), {get: () -> { var s = Online.getSelf(); return s != null && s.bfSide; }, needsPerms: false},
			(() -> Online.send("swapSides")));
		addRow(Online.tr("settings.teamMode", "Team Mode"), Online.tr("settings.teamModeDesc", "Average performance with a teammate."), {get: () -> Online.getRoomState().teamMode, needsPerms: true},
			(() -> sendPerm("teamMode")));
		addRow(Online.tr("settings.oneLane", "One Lane Mode"), Online.tr("settings.oneLaneDesc", "Everybody plays on the same side."), {get: () -> Online.getRoomState().royalMode, needsPerms: true},
			(() -> sendPerm("royalMode")));
		addRow(Online.tr("settings.oneLaneOpponent", "One Lane Mode Opponent Side"), Online.tr("settings.oneLaneOpponentDesc", "Use opponent side for One Lane Mode."), {get: () -> Online.getRoomState().royalModeDadSide, needsPerms: true},
			(() -> sendPerm("royalModeDadSide")), () -> Online.getRoomState().royalMode);
		addRow(Online.tr("settings.hideGF", "Hide Girlfriend"), Online.tr("settings.hideGFDesc", "Hides GF from the stage."), {get: () -> Online.getRoomState().hideGF, needsPerms: true},
			(() -> sendPerm("toggleGF")));
		addRow(Online.tr("settings.winCondition", "Win Condition"), Online.tr("settings.winConditionDesc", "Switch the winning condition."), {get: () -> false, needsPerms: true, noCheckbox: true, descFunc: () -> {
			var c:Int = Std.int(cast Online.getRoomState().winCondition);
			return (switch (c) {
				case 0: Online.tr("settings.winAccuracy", "Highest Accuracy wins");
				case 1: Online.tr("settings.winScore", "Highest Score wins");
				case 2: Online.tr("settings.winMisses", "Least Misses wins");
				case 3: Online.tr("settings.winFp", "Most FP wins");
				default: Online.tr("settings.winCombo", "Highest Combo wins");
			}) + " " + Online.tr("settings.acceptChange", "(ACCEPT to change)");
		}}, (() -> sendPerm("nextWinCondition")));
		addRow(Online.tr("settings.gameSettings", "Game Settings"), Online.tr("settings.gameSettingsDesc", "Open Codename Engine's settings menu."), {get: () -> false, needsPerms: false, noCheckbox: true, descFunc: () -> Online.tr("settings.openOptions", "Open Options")},
			(() -> {
				close();
				FlxG.switchState(new funkin.options.OptionsMenu((_) -> FlxG.switchState(new OnlineRoomState())));
			}));
		var headerBar = new FlxSprite().makeGraphic(FlxG.width, 62, 0xFF000000);
		root.add(headerBar);
		var footerBar = new FlxSprite(0, FlxG.height - 42).makeGraphic(FlxG.width, 42, 0xFF000000);
		root.add(footerBar);
		titleText = new FunkinText(0, 14, FlxG.width, Online.tr("settings.title", "ROOM SETTINGS"), 32);
		titleText.alignment = CENTER;
		root.add(titleText);
		footerText = new FunkinText(40, FlxG.height - 32, FlxG.width - 80, Online.tr("settings.footer", "UP/DOWN move - ACCEPT toggle - BACK close"), 16);
		footerText.alpha = 0.75;
		root.add(footerText);

		for (child in root.members) if (child != null) child.cameras = [cam];

		OnlineClient.sendStatus("In the Room Settings");
	}

	function sendPerm(type:String) {
		if (!Online.hasPerms()) {
			Alert.alert(Online.tr("settings.noPermTitle", "No permission"), Online.tr("settings.noPermDesc", "Only the host can do that!"));
			return;
		}
		Online.send(type);
	}

	function addRow(title:String, description:String, data:{get:Void->Bool, needsPerms:Bool, ?noCheckbox:Bool, ?descFunc:Void->String}, onClick:Void->Void, ?visible:Void->Bool) {
		options.push(new SettingRow(root, title, description, data, onClick, visible));
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if (!Online.isConnected()) {
			close();
			return;
		}
		if (controls.BACK || FlxG.keys.justPressed.ESCAPE) {
			close();
			return;
		}
		if (mouseSelectTime > 0) mouseSelectTime -= elapsed;
		var mouseMovedNow = FlxG.mouse.justMoved || FlxG.mouse.justPressed;
		if (mouseMovedNow) mouseSelectTime = 0.5;

		var visible:Array<SettingRow> = [];
		for (row in options) if (row.isVisible()) visible.push(row);
		if (visible.length == 0) return;

		if (controls.UP_P || FlxG.mouse.wheel > 0) curSelected--;
		else if (controls.DOWN_P || FlxG.mouse.wheel < 0) curSelected++;
		if (curSelected < 0) curSelected = visible.length - 1;
		if (curSelected >= visible.length) curSelected = 0;

		var rowH:Float = 78;
		var targetScroll = Math.max(0, curSelected * rowH - 300);
		scrollY = FlxMath.lerp(scrollY, targetScroll, elapsed * 12);
		var startY = 68 - scrollY;
		var minY:Float = 62;
		var maxY:Float = FlxG.height - 42;

		for (i in 0...visible.length) {
			var row = visible[i];
			var y = startY + i * rowH;
			var onScreen = y + 68 > minY && y < maxY;
			row.layout(40, y, i == curSelected, elapsed, onScreen);
			if (mouseMovedNow && onScreen && FlxG.mouse.overlaps(row.hitbox, cam)) curSelected = i;
			var clicked = onScreen && FlxG.mouse.justPressed && FlxG.mouse.overlaps(row.hitbox, cam);
			var accepted = onScreen && i == curSelected && controls.ACCEPT;
			if (clicked || accepted) {
				CoolUtil.playMenuSFX(CONFIRM);
				row.onClick();
				break;
			}
		}
	}

	override function destroy() {
		if (cam != null && FlxG.cameras.list.contains(cam)) FlxG.cameras.remove(cam, true);
		super.destroy();
	}
}

class SettingRow {
	public var hitbox:FlxSprite;
	var bg:FlxSprite;
	var checkbox:FlxSprite;
	var check:FlxSprite;
	var text:FlxText;
	var desc:FlxText;
	var title:String;
	var baseDesc:String;
	var data:Dynamic;
	public var onClick:Void->Void;
	var visibleFunc:Void->Bool;
	var noCheckbox:Bool;
	var needsPerms:Bool;

	public function new(root:FlxGroup, title:String, description:String, data:Dynamic, onClick:Void->Void, ?visible:Void->Bool) {
		this.title = title;
		this.baseDesc = description;
		this.data = data;
		this.onClick = onClick;
		this.visibleFunc = visible;
		this.noCheckbox = data.noCheckbox == true;
		this.needsPerms = data.needsPerms == true;

		hitbox = new FlxSprite().makeGraphic(1000, 68, 0x8A000000);
		root.add(hitbox);
		bg = hitbox;

		if (!noCheckbox) {
			checkbox = new FlxSprite().makeGraphic(32, 32, FlxColor.TRANSPARENT);
			FlxSpriteUtil.drawRect(checkbox, 0, 0, 32, 32, FlxColor.TRANSPARENT, {thickness: 3, color: FlxColor.WHITE});
			root.add(checkbox);

			check = new FlxSprite().loadGraphic(Paths.image('check'));
			check.setGraphicSize(32, 32);
			check.updateHitbox();
			root.add(check);
		}

		text = new FlxText(0, 0, 0, title);
		text.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		root.add(text);

		desc = new FlxText(0, 0, 0, description);
		desc.setFormat(Paths.font("vcr.ttf"), 15, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		root.add(desc);
	}

	public function isVisible():Bool {
		return visibleFunc == null || visibleFunc();
	}

	public function layout(x:Float, y:Float, selected:Bool, elapsed:Float, onScreen:Bool = true) {
		bg.visible = onScreen;
		text.visible = onScreen;
		desc.visible = onScreen;
		if (checkbox != null) checkbox.visible = onScreen;
		if (check != null) check.visible = onScreen;
		bg.x = x;
		bg.y = y;
		bg.alpha = selected ? 1 : 0.75;
		if (checkbox != null) {
			checkbox.x = x + 12;
			checkbox.y = y + 18;
			checkbox.alpha = needsPerms && !Online.hasPerms() ? 0.4 : 1;
		}
		if (check != null) {
			check.x = x + 12 + (32 - check.width) / 2;
			check.y = y + 18 + (32 - check.height) / 2;
			var checked:Bool = onScreen && cast data.get();
			if (checked) {
				check.visible = true;
				check.alpha = 1;
				check.angle = 0;
			} else {
				check.visible = false;
			}
			if (check.visible) check.alpha = needsPerms && !Online.hasPerms() ? 0.4 : check.alpha;
		}
		text.x = x + (noCheckbox ? 16 : 56);
		text.y = y + 4;
		text.alpha = selected ? 1 : 0.8;
		if (needsPerms && !Online.hasPerms()) text.alpha *= 0.55;
		desc.x = text.x;
		desc.y = y + 34;
		desc.alpha = text.alpha * 0.85;
		desc.text = data.descFunc != null ? Std.string(data.descFunc()) : baseDesc;
		if (desc.text == null) desc.text = baseDesc;
	}
}
#end
