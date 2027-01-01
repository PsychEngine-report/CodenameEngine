package funkin.online;

#if ONLINE_ENABLED

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.backend.assets.Paths;
import openfl.display.BitmapData;

class ProfileBox extends FlxSpriteGroup {
	public var user:String = "";
	public var verified:Bool = false;
	public var sizeAdd:Int = 0;
	public var cardHeight:Int = 50;
	public var autoCardHeight:Bool = true;
	public var avatarMaxSize:Int = 100;
	var bg:FlxSprite;
	public var avatar:FlxSprite;
	public var text:FlxText;
	public var desc:FlxText;
	var cardHue:Float = 230;
	var destroyed:Bool = false;
	var avatarRequestedFor:String = null;

	public function new(?name:String, verified:Bool = false, height:Int = 50, sizeAdd:Int = 0) {
		super();
		this.sizeAdd = sizeAdd;
		this.cardHeight = height;
		bg = new FlxSprite();
		bg.alpha = 0.8;
		add(bg);
		avatar = new FlxSprite();
		avatar.visible = false;
		avatar.antialiasing = true;
		add(avatar);
		text = new FlxText(0, 0, 0, "");
		text.setFormat(Paths.font("vcr.ttf"), 16 + sizeAdd, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(text);
		desc = new FlxText(0, 0, 0, "");
		desc.setFormat(Paths.font("vcr.ttf"), 14 + sizeAdd, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(desc);
		updateData(name, verified);
	}

	function drawBG() {
		if (destroyed) return;
		var w:Int = 320 + 10 * sizeAdd;
		var h:Int = cardHeight < 50 ? 50 : cardHeight;
		bg.makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(bg, 0, 0, w, h, 40, 40, FlxColor.fromHSL(cardHue, 0.25, 0.25));
		bg.updateHitbox();
		width = w;
		height = h;
	}

	public function updateData(?name:String, verified:Bool = false, ?height:Int = null) {
		if (destroyed || bg == null) return;
		if (name != null && name != user) {
			if (avatarRequestedFor != name) {
				avatarRequestedFor = null;
				avatar.visible = false;
			}
			user = name;
		}
		this.verified = verified;
		if (height != null) cardHeight = height;
		if (!verified) {
			avatar.visible = false;
			avatarRequestedFor = null;
		}
		text.text = user;
		desc.text = "";
		drawBG();
		updatePositions();
		if (verified) requestAvatar();
	}

	function requestAvatar() {
		if (destroyed || !verified || user == null || user == "" || avatarRequestedFor == user) return;
		var requestedUser = user;
		avatarRequestedFor = requestedUser;
		OnlineAuth.fetchUserAvatar(requestedUser, function(bytes:haxe.io.Bytes) {
			if (destroyed || avatarRequestedFor != requestedUser || user != requestedUser) return;
			if (bytes == null || bytes.length == 0) {
				avatar.visible = false;
				updatePositions();
				return;
			}
			try {
				var bmp = BitmapData.fromBytes(bytes);
				if (bmp == null) {
					avatar.visible = false;
					updatePositions();
					return;
				}
				var graphic = FlxGraphic.fromBitmapData(bmp);
				avatar.loadGraphic(graphic);
				avatar.visible = true;
				avatar.alpha = 1;
				updatePositions();
			} catch (e:Dynamic) {
				avatar.visible = false;
				updatePositions();
			}
		});
	}

	function fitAvatar(maxSize:Float) {
		if (avatar == null || !avatar.visible || avatar.frameWidth <= 0 || avatar.frameHeight <= 0) return;
		if (maxSize <= 0) return;
		var s:Float = maxSize / Math.max(avatar.frameWidth, avatar.frameHeight);
		avatar.scale.set(s, s);
		avatar.updateHitbox();
	}

	public function updatePositions() {
		if (destroyed || bg == null) return;
		var cardW:Float = bg.width;
		var baseX:Float = x;
		var baseY:Float = y;
		var innerW:Float = Math.max(1, cardW - 20);

		var hasAvatar:Bool = avatar != null && avatar.visible;
		if (hasAvatar) fitAvatar(avatarMaxSize);

		if (hasAvatar) {
			avatar.x = baseX + 20;
			avatar.y = baseY + (bg.height - avatar.height) / 2;
			text.alignment = LEFT;
			text.x = avatar.x + avatar.width + 20;
			text.y = baseY + 15;
			text.fieldWidth = Math.max(1, cardW - (text.x - baseX) - 20);
		} else {
			text.fieldWidth = innerW;
			text.alignment = CENTER;
			text.x = baseX + 10;
			text.y = baseY + 15;
		}
		text.updateHitbox();

		var hasDesc:Bool = desc.text != null && desc.text.length > 0;
		if (hasAvatar) {
			desc.alignment = LEFT;
			desc.x = text.x;
			desc.fieldWidth = Math.max(1, cardW - (desc.x - baseX) - 20);
		} else {
			desc.fieldWidth = innerW;
			desc.alignment = CENTER;
			desc.x = baseX + 10;
		}
		desc.y = text.y + text.height + (hasDesc ? 5 : 0);
		if (hasDesc) desc.updateHitbox();
		else desc.height = 0;

		if (autoCardHeight) {
			var needed:Int = Std.int((hasDesc ? desc.y + desc.height : text.y + text.height) - baseY + 20);
			if (hasAvatar) needed = Std.int(Math.max(needed, avatarMaxSize + 40));
			if (needed < 50) needed = 50;
			if (needed != cardHeight) {
				cardHeight = needed;
				drawBG();
			}
		}
		if (hasAvatar) {
			avatar.y = baseY + (bg.height - avatar.height) / 2;
		}
	}
}
#end
