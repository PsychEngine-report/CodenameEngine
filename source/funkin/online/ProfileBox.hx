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
import openfl.display.BitmapDataChannel;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class ProfileBox extends FlxSpriteGroup {
	public var user:String = "";
	public var displayName:String = "";
	public var roleColorHex:String = "";
	public var verified:Bool = false;
	public var sizeAdd:Int = 0;
	public var cardHeight:Int = 50;
	public var autoCardHeight:Bool = true;
	public var avatarMaxSize:Int = 100;
	var bg:FlxSprite;
	public var avatar:FlxSprite;
	public var text:FlxText;
	public var desc:FlxText;
	var profileHue:Float = 250;
	var profileHue2:Null<Float> = null;
	var destroyed:Bool = false;
	var avatarRequestedFor:String = null;
	var nameRefreshTimer:Float = 0;

	public function new(?name:String, verified:Bool = false, height:Int = 50, sizeAdd:Int = 0) {
		super();
		this.sizeAdd = sizeAdd;
		this.cardHeight = height;
		bg = new FlxSprite();
		bg.alpha = 0.8;
		add(bg);
		avatar = new FlxSprite();
		avatar.makeGraphic(1, 1, FlxColor.TRANSPARENT);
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
		var top:FlxColor = profileHue < 0 ? 0xFF282C34 : FlxColor.fromHSL(profileHue, 0.35, 0.20);
		var bottom:FlxColor = profileHue2 == null ? top : FlxColor.fromHSL(profileHue2, 0.40, 0.15);
		var pixels:BitmapData = new BitmapData(w, h, true, 0x00000000);
		for (y in 0...h) {
			var rowColor:FlxColor = top;
			if (profileHue2 != null) {
				var t:Float = h <= 1 ? 0 : y / (h - 1);
				rowColor = FlxColor.interpolate(top, bottom, t);
			}
			pixels.fillRect(new Rectangle(0, y, w, 1), rowColor);
		}
		var maskSprite:FlxSprite = new FlxSprite();
		maskSprite.makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(maskSprite, 0, 0, w, h, 40, 40, FlxColor.WHITE);
		if (maskSprite.pixels != null)
			pixels.copyChannel(maskSprite.pixels, new Rectangle(0, 0, w, h), new Point(), BitmapDataChannel.ALPHA, BitmapDataChannel.ALPHA);
		maskSprite.destroy();
		var graphic:FlxGraphic = FlxGraphic.fromBitmapData(pixels);
		if (graphic != null) bg.loadGraphic(graphic);
		bg.updateHitbox();
		width = w;
		height = h;
	}

	public function updateData(?name:String, verified:Bool = false, ?height:Int = null) {
		if (destroyed || bg == null) return;
		if (name != null && name != user) {
			user = name;
			avatarRequestedFor = null;
			avatar.visible = false;
		}
		this.verified = verified;
		if (height != null) cardHeight = height;
		displayName = user == null ? "" : OnlineAuth.formatDisplayName(user);
		roleColorHex = user == null ? "" : OnlineAuth.getRoleColorHex(user);
		var profile = user == null ? null : OnlineAuth.getProfileColors(user);
		profileHue = profile != null ? profile.hue : 250;
		profileHue2 = profile != null ? profile.hue2 : null;
		text.text = displayName;
		applyTextColor();
		desc.text = "";
		drawBG();
		updatePositions();
		requestAvatar();
	}

	function applyTextColor() {
		if (text == null) return;
		var parsed:Null<FlxColor> = roleColorHex != null && roleColorHex != "" ? FlxColor.fromString(roleColorHex) : null;
		text.color = parsed != null ? parsed : FlxColor.WHITE;
	}

	public function refreshDisplayName() {
		if (destroyed || text == null) return;
		var formatted:String = user == null ? "" : OnlineAuth.formatDisplayName(user);
		var color:String = user == null ? "" : OnlineAuth.getRoleColorHex(user);
		var profile = user == null ? null : OnlineAuth.getProfileColors(user);
		var newHue:Float = profile != null ? profile.hue : 250;
		var newHue2:Null<Float> = profile != null ? profile.hue2 : null;
		var profileChanged:Bool = profileHue != newHue || profileHue2 != newHue2;
		if (displayName == formatted && text.text == formatted && roleColorHex == color && !profileChanged) return;
		displayName = formatted;
		roleColorHex = color;
		profileHue = newHue;
		profileHue2 = newHue2;
		text.text = formatted;
		applyTextColor();
		if (profileChanged) drawBG();
		if (bg != null) updatePositions();
	}

	function requestAvatar() {
		if (destroyed || user == null || user == "" || avatarRequestedFor == user) return;
		var requestedUser:String = user;
		avatarRequestedFor = requestedUser;
		if (!OnlineClient.isCodenameServer()) {
			refreshDisplayName();
			avatar.visible = false;
			updatePositions();
			return;
		}
		OnlineAuth.resolveUserAvatar(requestedUser, function(bytes:haxe.io.Bytes) {
			if (destroyed || avatarRequestedFor != requestedUser || user != requestedUser) return;
			refreshDisplayName();
			if (bytes != null && bytes.length > 0) {
				try {
					var bmp:BitmapData = BitmapData.fromBytes(bytes);
					if (applyAvatarBitmap(bmp)) return;
				} catch (_:Dynamic) {}
			}
			avatar.visible = false;
			updatePositions();
		});
	}

	function applyAvatarBitmap(bmp:BitmapData):Bool {
		if (bmp == null || bmp.width <= 0 || bmp.height <= 0) return false;
		var w:Int = bmp.width;
		var h:Int = bmp.height;
		var cornerRadius:Float = Math.min(w, h) * (25.0 / 140.0);
		var maskSprite:FlxSprite = new FlxSprite();
		maskSprite.makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(maskSprite, 0, 0, w, h, cornerRadius * 2, cornerRadius * 2, FlxColor.WHITE);
		var rounded:BitmapData = bmp.clone();
		if (maskSprite.pixels != null)
			rounded.copyChannel(maskSprite.pixels, new Rectangle(0, 0, w, h), new Point(), BitmapDataChannel.ALPHA, BitmapDataChannel.ALPHA);
		maskSprite.destroy();
		var graphic:FlxGraphic = FlxGraphic.fromBitmapData(rounded);
		if (graphic == null) return false;
		avatar.loadGraphic(graphic);
		avatar.visible = true;
		avatar.alpha = 1;
		avatar.scale.set(1, 1);
		avatar.updateHitbox();
		updatePositions();
		return true;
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

	override function update(elapsed:Float) {
		super.update(elapsed);
		if (destroyed || user == null || user == "") return;
		nameRefreshTimer -= elapsed;
		if (nameRefreshTimer <= 0) {
			nameRefreshTimer = 0.25;
			refreshDisplayName();
		}
	}

	override function destroy() {
		destroyed = true;
		avatarRequestedFor = null;
		super.destroy();
	}
}
#end
