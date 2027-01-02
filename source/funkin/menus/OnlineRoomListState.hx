package funkin.menus;

#if ONLINE_ENABLED

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatState;
import funkin.backend.assets.Paths;
import funkin.backend.utils.CoolUtil;
import funkin.online.Alert;
import funkin.online.LoadingScreen;
import funkin.online.Online;
import funkin.online.OnlineClient;

class OnlineRoomListState extends MusicBeatState {
	public static var instance:OnlineRoomListState;
	public var items:FlxTypedGroup<RoomBox>;
	public var selected(default, set):Int = 0;
	function set_selected(v:Int):Int {
		if (items == null || items.length == 0) v = 0;
		else if (v >= items.length) v = items.length - 1;
		else if (v < 0) v = 0;
		return selected = v;
	}
	public var camFollow:FlxObject;
	var refreshTimer:Float = 5;
	var tip:FunkinText;
	var tipBg:FlxSprite;
	var emptyMessage:FunkinText;
	var loadingNow:Bool = false;

	override function create() {
		super.create();
		instance = this;
		OnlineClient.init();
		FlxG.mouse.visible = true;
		camFollow = new FlxObject(0, 0, 1, 1);

		var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xff252844;
		bg.updateHitbox();
		bg.screenCenter();
		bg.scrollFactor.set(0, 0);
		add(bg);

		add(items = new FlxTypedGroup<RoomBox>());

		tip = new FunkinText(0, FlxG.height - 60, 0, Online.tr("rooms.tip", "ACCEPT - Enter selected room.   R - Refresh   BACK - Return"), 18);
		tip.screenCenter(X);
		tip.alpha = 0.7;
		add(tip);

		emptyMessage = new FunkinText(0, 0, FlxG.width, Online.tr("rooms.empty", "No available rooms found!"), 20);
		emptyMessage.alignment = CENTER;
		emptyMessage.screenCenter();
		emptyMessage.visible = false;
		add(emptyMessage);

		refreshRooms();
		refreshTimer = 5;
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if (items == null) return;
		if (controls.UP_P || FlxG.keys.justPressed.UP) selected--;
		else if (controls.DOWN_P || FlxG.keys.justPressed.DOWN) selected++;

		if (FlxG.keys.justPressed.R) refreshRooms();
		else if (controls.BACK || FlxG.keys.justPressed.ESCAPE) {
			FlxG.switchState(new OnlineMenuState());
			return;
		}

		refreshTimer -= elapsed;
		if (refreshTimer <= 0) {
			refreshTimer = 5;
			refreshRooms();
		}

		tip.visible = items.length > 0;
		if (items.length > 0) {
			var cur = items.members[selected];
			if (cur != null && camFollow != null) camFollow.setPosition(cur.hitbox.getMidpoint().x, cur.hitbox.getMidpoint().y);
		}
	}

	function refreshRooms() {
		if (loadingNow || items == null || emptyMessage == null) return;
		loadingNow = true;
		if (items.length == 0) emptyMessage.visible = false;
		var lastCode:String = null;
		if (items.length > 0 && selected < items.length && items.members[selected] != null)
			lastCode = items.members[selected].code;

		OnlineClient.getAvailableRooms(null, function(err, rooms) {
			loadingNow = false;
			if (FlxG.state != this) return;
			items.clear();
			if (err != null) {
				Alert.alert(Online.tr("rooms.errorTitle", "Couldn't connect!"), "ERROR: " + Std.string(err));
				emptyMessage.visible = true;
				return;
			}
			var i = 0;
			var newSelected:Null<Int> = null;
			for (room in rooms) {
				var box = new RoomBox(room);
				box.ID = i++;
				items.add(box);
				if (box.code == lastCode) newSelected = box.ID;
			}
			emptyMessage.visible = items.length <= 0;
			if (newSelected != null) selected = newSelected;
			selected = selected;
		});
	}

	public function getAddress():String {
		return OnlineClient.getDefaultServer();
	}
}

class RoomBox extends FlxSpriteGroup {
	public var code:String = "";
	var bg:FlxSprite;
	var title:FlxText;
	var ping:FlxText;
	var detailsTxt:FlxText;
	public var hitbox:FlxObject;

	public function new(room:Dynamic) {
		super();
		var meta:Dynamic = room.metadata;
		var name:String = meta != null && meta.name != null ? Std.string(meta.name)
			: (room.player != null ? Std.string(room.player)
			: (room.name != null ? Std.string(room.name) : "???"));
		code = Std.string(room.roomId != null ? room.roomId : (room.code != null ? room.code : ""));
		var pingMs:Dynamic = meta != null && meta.ping != null ? meta.ping : (room.ping != null ? room.ping : null);
		var points:Dynamic = meta != null ? meta.points : null;
		var verified:Bool = meta != null && meta.verified == true;
		var clients:Dynamic = room.clients != null ? room.clients : (meta != null ? meta.clients : 0);
		var maxClients:Dynamic = room.maxClients != null ? room.maxClients : (meta != null ? meta.maxClients : 0);

		hitbox = new FlxObject(0, 0, 700, 0);
		bg = new FlxSprite().makeGraphic(700, 1, 0x81000000);
		add(bg);

		title = new FlxText(0, 0, bg.width - 20, '[$clients/$maxClients] ' + name + (points != null ? ' [${points}FP]' : ''));
		title.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.WHITE, LEFT);
		title.setPosition(10, 10);
		if (verified) title.color = FlxColor.YELLOW;
		add(title);

		ping = new FlxText(0, 0, bg.width - 20, (pingMs == null ? "?" : Std.string(pingMs)) + "ms");
		ping.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, RIGHT);
		ping.setPosition(10, title.y);
		add(ping);

		detailsTxt = new FlxText(0, 0, bg.width - 20, Online.tr("rooms.enter", "> Enter: {0} <", [code]));
		detailsTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER);
		detailsTxt.setPosition(10, title.y + title.height + 20);
		add(detailsTxt);

		bg.scale.y = title.y + title.height + 10;
		bg.updateHitbox();
		screenCenter(X);
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		hitbox.x = x;
		hitbox.y = y;
		var st = OnlineRoomListState.instance;
		if (st == null) return;
		if (FlxG.mouse.overlaps(hitbox) && (FlxG.mouse.deltaX != 0 || FlxG.mouse.deltaY != 0 || FlxG.mouse.justPressed))
			st.selected = ID;

		if (ID == st.selected) {
			alpha = 1;
			detailsTxt.visible = true;
			hitbox.height = detailsTxt.y - hitbox.y + detailsTxt.height;
			if (st.controls.ACCEPT || (FlxG.mouse.justPressed && FlxG.mouse.overlaps(hitbox))) {
				CoolUtil.playMenuSFX(CONFIRM);
				LoadingScreen.toggle(true);
				OnlineClient.joinRoom('$code;${st.getAddress()}', function(err:Bool) {
					LoadingScreen.toggle(false);
					if (err) {
						Alert.alert(Online.tr("rooms.errorTitle", "Couldn't connect!"), "Connection failed");
						return;
					}
					FlxG.switchState(new OnlineRoomState());
				});
			}
		} else {
			alpha = 0.6;
			detailsTxt.visible = false;
			hitbox.height = bg.height;
		}
		if (ID > 0 && st.items.members[ID - 1] != null)
			y = st.items.members[ID - 1].y + st.items.members[ID - 1].hitbox.height + 20;
	}
}
#end
