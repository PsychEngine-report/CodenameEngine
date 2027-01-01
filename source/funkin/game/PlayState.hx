package funkin.game;

import flixel.FlxState;
import flixel.FlxSubState;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;
import flixel.sound.FlxSoundData;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.tweens.misc.VarTween;
import flixel.ui.FlxBar;
import flixel.util.FlxColor;
import flixel.util.FlxSort;
import flixel.util.FlxTimer;
import funkin.backend.FunkinText;
import funkin.backend.chart.Chart;
import funkin.backend.chart.ChartData;
import funkin.backend.chart.EventsData;
import funkin.backend.scripting.DummyScript;
import funkin.backend.scripting.Script;
import funkin.backend.scripting.ScriptPack;
import funkin.backend.scripting.events.*;
import hscript.utils.UnsafeReflect;
import funkin.backend.scripting.events.gameplay.*;
import funkin.backend.scripting.events.note.*;
import funkin.backend.scripting.events.character.CharacterChangeEvent;
import funkin.backend.system.Conductor;
import funkin.backend.system.RotatingSpriteGroup;
import funkin.editors.SaveWarning;
import funkin.editors.charter.Charter;
import funkin.editors.charter.CharterSelection;
import funkin.game.SplashHandler;
import funkin.game.cutscenes.*;
import funkin.game.scoring.*;
import funkin.game.scoring.RatingManager.Rating;
import funkin.menus.*;
import funkin.backend.week.WeekData;
import funkin.savedata.FunkinSave;
import haxe.io.Path;

using StringTools;

@:access(flixel.text.FlxText.FlxTextFormatRange)
@:access(funkin.game.StrumLine)
class PlayState extends MusicBeatState
{
	/**
	 * Current PlayState instance.
	 */
	public static var instance:PlayState = null;

	/**
	 * SONG DATA (Chart, Metadata).
	 */
	public static var SONG:ChartData;
	/**
	 * Whenever the song is being played in Story Mode.
	 */
	public static var isStoryMode:Bool = false;
	/**
	 * The week data of the current week
	 */
	public static var storyWeek:WeekData = null;
	/**
	 * The remaining songs in the Story Mode playlist.
	 */
	public static var storyPlaylist:Array<String> = [];
	/**
	 * The remaining variations to play with the Story Mode
	 */
	public static var storyVariations:Array<String> = [];
	/**
	 * The selected difficulty name.
	 */
	public static var difficulty:String = Flags.DEFAULT_DIFFICULTY;
	/**
	 * The selected variation name. (It can be null)
	 */
	public static var variation:Null<String>;
	/**
	 * Whenever the week is coming from the mods folder or not.
	 */
	public static var fromMods:Bool = false;
	/**
	 * Whenever Charting Mode is enabled for this song.
	 */
	public static var chartingMode:Bool = false;
	/**
	 * Whenever the song is started with opponent mode on.
	 */
	public static var opponentMode:Bool = Flags.DEFAULT_OPPONENT_MODE;
	/**
	 * Whenever the song is started with co-op mode on.
	 */
	public static var coopMode:Bool = Flags.DEFAULT_COOP_MODE;

	/**
	 * Script Pack of all the scripts being ran.
	 */
	public var scripts:ScriptPack;

	#if ONLINE_ENABLED
	// ONLINE
	public var online:Bool = false;
	public var onlineSID:String = null;
	public var onlineWaitingForStart:Bool = false;
	public var onlineCanEndSong:Bool = false;
	public var onlineEndedSent:Bool = false;
	public var onlineLastHold:Bool = false;
	public var onlineLastComboSent:Int = 0;
	public var onlineMaxCombo:Int = 0;
	public var onlineReadySent:Bool = false;
	public var onlineReadyText:FunkinText = null;
	public var onlineCam:FlxCamera = null;
	private var onlineAutoReadyDelay:Float = 0.4;
	private var onlineScoreTexts:Map<String, FunkinText> = new Map();
	private var onlineScoreTimer:Float = 0;
	private var onlineChatBox:funkin.online.ChatBox = null;
	private var onlineLeavePie:funkin.online.LeavePie = null;
	public var onlinePaused:Bool = false;
	public var onlineHealthOffset:Float = 0;
	private var onlinePlayerChars:Map<String, Array<Character>> = new Map();
	private var onlineCloneByKey:Map<String, Character> = new Map();
	private var onlineCharacterSyncEntries:Array<Dynamic> = [];
	private var onlineCharacterSyncSettings:Map<String, Bool> = new Map();
	private var onlineCharacterAnimSyncDisabled:Map<String, Bool> = new Map();
	private var onlineSourceOffsets:Map<Character, Float> = new Map();
	private var onlineCharacterSlotRefs:Array<Dynamic> = [];
	private var onlineHideGF:Bool = false;
	#end

	/**
	 * Array of all the players in the stage.
	 */
	public var strumLines:FlxTypedGroup<StrumLine> = new FlxTypedGroup<StrumLine>();

	/**
	 * Death counter on current week (or song if from freeplay).
	 */
	public static var deathCounter:Int = 0;
	/**
	 * Game Over Song. (assets/music/gameOver.ogg).
	 */
	public var gameOverSong:String = Flags.DEFAULT_GAMEOVER_MUSIC;
	/**
	 * Game Over Song. (assets/sounds/gameOverSFX.ogg).
	 */
	public var lossSFX:String = Flags.DEFAULT_GAMEOVERSFX_SOUND;
	/**
	 * Game Over End SFX, used when retrying. (assets/sounds/gameOverEnd.ogg).
	 */
	public var retrySFX:String = Flags.DEFAULT_GAMEOVEREND_SOUND;

	/**
	 * Current Stage.
	 */
	public var stage:Stage;
	/**
	 * Whenever the score will save when you beat the song.
	 */
	public var validScore:Bool = true;
	/**
	 * Whenever the player can die.
	 */
	public var canDie:Bool = !opponentMode && !coopMode;
	/**
	 * Whenever Ghost Tapping is enabled.
	 */
	public var ghostTapping:Bool = Options.ghostTapping;
	/**
	 * Whenever the opponent can die.
	 */
	public var canDadDie:Bool = opponentMode && !coopMode;
	/**
	 * Current scroll speed for all strums.
	 * To set a scroll speed for a specific strum, use `strum.scrollSpeed`.
	 */
	public var scrollSpeed:Float = 0;
	/**
	 * Whenever the game is in downscroll or not. (Can be set)
	 */
	public var downscroll(get, set):Bool;

	private inline function set_downscroll(v:Bool) return camHUD.downscroll = v;
	private inline function get_downscroll():Bool return camHUD.downscroll;

	/**
	 * Instrumental sound (Inst.ogg).
	 */
	public var inst:FlxSound;
	/**
	 * Vocals sound (Vocals.ogg).
	 */
	public var vocals:FlxSound;

	/**
	 * Dad character.
	 */
	public var dad(get, set):Character;
	/**
	 * Girlfriend character.
	 */
	public var gf(get, set):Character;
	/**
	 * Boyfriend character.
	 */
	public var boyfriend(get, set):Character;
	/**
	 * Boyfriend character.
	 * Same as boyfriend, just shorter.
	**/
	public var bf(get, set):Character;

	/**
	 * Strum line position.
	 */
	public var strumLine:FlxObject;
	/**
	 * Number of ratings.
	 */
	public var ratingNum:Int = 0;

	/**
	 * Object defining the camera follow target.
	 */
	public var camFollow:FlxObject;

	/**
	 * Point defining the camera follow offset.
	 * Used for the "Camera Movement" event.
	 */
	public var cameraFocusOffset:FlxPoint;

	/**
	 * Previous cam follow.
	 */
	private static var smoothTransitionData:PlayStateTransitionData;
	/**
	 * Player strums.
	 */
	public var playerStrums(get, set):StrumLine;
	/**
	 * CPU strums.
	 */
	public var cpuStrums(get, set):StrumLine;
	/**
	 * Shortcut to `playerStrums`.
	 */
	public var player(get, set):StrumLine;
	/**
	 * Shortcut to `cpuStrums`.
	 */
	public var cpu(get, set):StrumLine;

	/**
	 * Note splashes container.
	 */
	public var splashHandler:SplashHandler;

	/**
	 * Whenever the vocals should be muted when a note is missed.
	 */
	public var muteVocalsOnMiss:Bool = Flags.DEFAULT_MUTE_VOCALS_ON_MISS;
	/**
	 * Whenever the player can press 7, 8 or 9 to access the debug menus.
	 */
	public var canAccessDebugMenus:Bool = !Flags.DISABLE_EDITORS;
	/**
	 * Whether or not to show the secret gitaroo pause.
	 */
	public var allowGitaroo:Bool = Flags.DEFAULT_GITAROO;
	/**
	 * Whether or not to bop the icons on beat.
	 */
	public var doIconBop:Bool = Flags.DEFAULT_ICONBOP;

	/**
	 * Current song name (lowercase).
	 */
	public var curSong:String = "";
	/**
	 * Current song name (lowercase and spaces to dashes).
	 */
	public var curSongID:String = "";
	/**
	 * Current stage name.
	 */
	public var curStage(get, set):String;

	/**
	 * Interval at which Girlfriend dances.
	 */
	public var gfSpeed(get, set):Int;

	/**
	 * Current health. Goes from 0 to maxHealth (defaults to 2).
	 */
	@:isVar public var health(get, set):Float = 1;

	/**
	 * Maximum health the player can have. Defaults to 2.
	 */
	public var maxHealth(default, set):Float = Flags.DEFAULT_MAX_HEALTH;
	/**
	 * Current combo.
	 */
	public var combo:Int = 0;

	/**
	 * Whenever the misses should show "Combo Breaks" instead of "Misses".
	 */
	public var comboBreaks:Bool = !Options.ghostTapping;
	/**
	 * Health bar background.
	 */
	public var healthBarBG:FlxSprite;
	/**
	 * Health bar.
	 */
	public var healthBar:FlxBar;

	/**
	 * Whenever the music has been generated.
	 */
	public var generatedMusic:Bool = false;
	/**
	 * Whenever the song is currently being started.
	 */
	public var startingSong:Bool = false;

	/**
	 * Player's icon.
	 */
	public var iconP1:HealthIcon;
	/**
	 * Opponent's icon.
	 */
	public var iconP2:HealthIcon;
	/**
	 * Every active icon that will be updated during gameplay (defaults to `iconP1` and `iconP1` between `create` and `postCreate` in scripts).
	 */
	public var iconArray:Array<HealthIcon> = [];

	/**
	 * Camera for the HUD (notes, misses).
	 */
	public var camHUD:HudCamera;
	/**
	 * Camera for the game (stages, characters).
	 */
	public var camGame:FlxCamera;

	/**
	 * The player's current score.
	 */
	public var songScore:Int = 0;
	/**
	 * The player's amount of misses.
	 */
	public var misses:Int = 0;
	/**
	 * The player's accuracy (shortcut to `accuracyPressedNotes / totalAccuracyAmount`).
	 */
	public var accuracy(get, set):Float;
	/**
	 * The number of pressed notes.
	 */
	public var accuracyPressedNotes:Float = 0;
	/**
	 * The total accuracy amount.
	 */
	public var totalAccuracyAmount:Float = 0;
	/**
	 * Tracks how much of each rating was received.
	 */
	public var hits:Map<String, Int> = [];

	/**
	 * FunkinText that shows your score.
	 */
	public var scoreTxt:FunkinText;
	/**
	 * FunkinText that shows your amount of misses.
	 */
	public var missesTxt:FunkinText;
	/**
	 * FunkinText that shows your accuracy.
	 */
	public var accuracyTxt:FunkinText;

	/**
	 * Score for the current week.
	 */
	public static var campaignScore:Int = 0;

	/**
	 * Misses for the current week.
	 */
	public static var campaignMisses:Int = 0;

	/**
	 * Accuracy for the current week.
	 */
	public static var campaignAccuracy(get, never):Float;

	public static var campaignAccuracyTotal:Float = 0;
	public static var campaignAccuracyCount:Float = 0;

	/**
	 * Number of each rating received for the current week.
	 */
	public static var campaignHits:Map<String, Int> = [];

	/**
	 * Camera zoom at which the game lerps to.
	 */
	public var defaultCamZoom:Float = Flags.DEFAULT_CAM_ZOOM;
	/**
	 * Speed at which the game camera zoom lerps to.
	 */
	public var camGameZoomLerp:Float = Flags.DEFAULT_CAM_ZOOM_LERP;
	/**
	 * The current multiplier for game camera zooming.
	 */
	public var camGameZoomMult:Float = Flags.DEFAULT_CAM_ZOOM_MULT;

	/**
	 * Camera zoom at which the hud lerps to.
	 */
	public var defaultHudZoom:Float = Flags.DEFAULT_HUD_ZOOM;
	/**
	 * Speed at which the hud camera zoom lerps to.
	 */
	public var camHUDZoomLerp:Float = Flags.DEFAULT_HUD_ZOOM_LERP;
	/**
	 * The current multiplier for game camera zooming.
	 */
	public var camHUDZoomMult:Float = Flags.DEFAULT_HUD_ZOOM_MULT;

	/**
	 * Camera zoom at which the cameras that zooms lerps to.
	 * (Only used if useCamZoomMult is on).
	 */
	public var defaultZoom:Float = Flags.DEFAULT_ZOOM;
	/**
	 * Speed at which the cameras that zooms zoom lerps to.
	 * (Only used if useCamZoomMult is on).
	 */
	public var camZoomLerp:Float = Flags.DEFAULT_ZOOM_LERP;

	/**
	 * Whenever cam zooming is enabled, enables on a note hit if not cancelled.
	 */
	public var camZooming:Bool = false;
	/**
	 * Interval of cam zooming (in conductor values).
	 * Example: If Interval is 1 and Beat Type is on MEASURE, it'll zoom every a measure.
	 * NOTE: Will set to 4 if not found any other time signatures unlike 4/4.
	 */
	public var camZoomingInterval:Float = Flags.DEFAULT_CAM_ZOOM_INTERVAL;
	/**
	 * Number of Conductor values to offset camZooming by.
	 */
	public var camZoomingOffset:Float = Flags.DEFAULT_CAM_ZOOM_OFFSET;
	/**
	 * Beat type for interval of cam zooming.
	 * Example: If Beat Type is on STEP and Interval is 2, it'll zoom every 2 steps.
	 * NOTE: Will set to BEAT if not found any other time signatures unlike 4/4.
	 */
	public var camZoomingEvery:BeatType = MEASURE;
	/**
	 * Stores what was the last beat for the cam zooming intervals.
	 */
	public var camZoomingLastBeat:Float;
	/**
	 * How strong the cam zooms should be (defaults to 1).
	 */
	public var camZoomingStrength:Float = Flags.DEFAULT_CAM_ZOOM_STRENGTH;
	/**
	 * Default multiplier for `maxCamZoom`.
	 */
	public var maxCamZoomMult:Float = Flags.MAX_CAMERA_ZOOM_MULT;
	/**
	 * Whether it should use a implementation where it multiplies the current camera zoom instead.
	 */
	public var useCamZoomMult:Bool = Flags.USE_CAM_ZOOM_MULT;
	/**
	 * The current multiplier for camera zooming.
	 * (Only used if useCamZoomMult is on).
	 */
	public var camZoomingMult:Float = Flags.DEFAULT_ZOOM;
	/**
	 * Maximum amount of zoom for the camera (based on `maxCamZoomMult` and the camera's zoom IF not set).
	 */
	public var maxCamZoom(get, default):Float = Math.NaN;

	private inline function get_maxCamZoom() return Math.isNaN(maxCamZoom) ? defaultCamZoom + (camZoomingMult * camGameZoomMult) : maxCamZoom;

	/**
	 * Zoom for the pixel assets.
	 */
	public static var daPixelZoom:Float = Flags.PIXEL_ART_SCALE;

	/**
	 * Whenever the game is currently in a cutscene or not.
	 */
	public var inCutscene:Bool = false;
	/**
	 * Whenever the game should play the cutscenes. Defaults to whenever the game is currently in Story Mode or not.
	 */
	public var playCutscenes:Bool = isStoryMode;
	/**
	 * Whenever the game has already played a specific cutscene for the current song. Check `startCutscene` for more details.
	 */
	public static var seenCutscene:Bool = false;
	/**
	 * Cutscene script path.
	 */
	public var cutscene:String = null;
	/**
	 * End cutscene script path.
	 */
	public var endCutscene:String = null;

	/**
	 * Last rating (may be null).
	 */
	public var curRating:ComboRating;

	/**
	 * Timer for the start countdown.
	 */
	public var startTimer:FlxTimer;
	/**
	 * Remaining events.
	 */
	public var events:Array<ChartEvent> = [];
	/**
	 * Current camera target. -1 means no automatic camera targeting.
	 */
	public var curCameraTarget:Int = 0;
	/**
	 * Length of the intro countdown.
	 */
	public var introLength:Int = Flags.DEFAULT_INTRO_LENGTH;
	/**
	 * Array of sprites for the intro.
	 */
	public var introSprites:Array<String> = Flags.DEFAULT_INTRO_SPRITES.copy();
	/**
	 * Array of sounds for the intro.
	 */
	public var introSounds:Array<String> = Flags.DEFAULT_INTRO_SOUNDS.copy();

	/**
	 * Whenever the game is paused or not.
	 */
	public var paused:Bool = false;
	/**
	 * Whenever the countdown has started or not.
	 */
	public var startedCountdown:Bool = false;
	/**
	 * Whenever the game can be paused or not.
	 */
	public var canPause:Bool = true;

	/**
	 * Format for the accuracy rating.
	 */
	public var accFormat:FlxTextFormat = new FlxTextFormat(0xFF888888, false, false, 0);
	/**
	 * Whenever the song is ending or not.
	 */
	public var endingSong:Bool = false;

	/**
	 * Group containing all of the combo sprites.
	 */
	public var comboGroup:RotatingSpriteGroup;
	/**
	 * Manager that helps judge note hits to return ratings.
	 */
	public var ratingManager:RatingManager = new RatingManager();
	/**
	 * Whenever the Rating sprites should be shown or not.
	 *
	 * NOTE: This is just a default value for the final value, the final value can be changed through notes hit events.
	 */
	public var defaultDisplayRating:Bool = true;
	/**
	 * Whenever the Combo sprite should be shown or not (like old Week 7 patches).
	 *
	 * NOTE: This is just a default value for the final value, the final value can be changed through notes hit events.
	 */
	public var defaultDisplayCombo:Bool = false;
	/**
	 * Minimum Combo Count to display the combo digits. Anything less than 0 means it won't be shown.
	 */
	public var minDigitDisplay:Int = 10;
	/**
	 * Array containing all of the note types names.
	 */
	public var noteTypesArray:Array<String> = [null];

	/**
	 * Hit window, in milliseconds. A Legacy CNE Hit window configuration,
	 * Don't use this, it's for mods that still uses the old judgement timing, instead use ratingManager.
	 */
	public var hitWindow:Float = Options.hitWindow;
	@:noCompletion @:dox(hide) private var _legacyRating:Rating = {name: "", window: 0, accuracy: 0, score: 0};

	@:noCompletion @:dox(hide) private var _startCountdownCalled:Bool = false;
	@:noCompletion @:dox(hide) private var _endSongCalled:Bool = false;

	@:dox(hide) var __vocalSyncTimer:Float = 1.0;

	private function get_accuracy():Float {
		if (accuracyPressedNotes <= 0) return -1;
		return totalAccuracyAmount / accuracyPressedNotes;
	}
	private function set_accuracy(v:Float):Float {
		if (accuracyPressedNotes <= 0)
			accuracyPressedNotes = 1;
		return totalAccuracyAmount = v * accuracyPressedNotes;
	}
	/**
	 * All combo ratings.
	 */
	public var comboRatings:Array<ComboRating> = [
		new ComboRating(0, "F", 0xFFFF4444),
		new ComboRating(0.5, "E", 0xFFFF8844),
		new ComboRating(0.7, "D", 0xFFFFAA44),
		new ComboRating(0.8, "C", 0xFFFFFF44),
		new ComboRating(0.85, "B", 0xFFAAFF44),
		new ComboRating(0.9, "A", 0xFF88FF44),
		new ComboRating(0.95, "S", 0xFF44FFFF),
		new ComboRating(1, "S++", 0xFF44FFFF),
	];

	public var detailsText:String = "";
	public var detailsPausedText:String = "";

	@:unreflective
	private var __cachedGraphics:Array<FlxGraphic> = [];

	/**
	 * Updates the rating.
	 */
	public function updateRating() {
		var rating = null;
		var acc = accuracy;  // caching since it has a getter with an operation  - Nex

		if (comboRatings != null && comboRatings.length > 0) for (e in comboRatings)
			if ((e.percent <= acc && e.maxMisses >= misses) && (rating == null || (rating.percent < e.percent && e.maxMisses >= misses)))
				rating = e;

		var event = gameAndCharsEvent("onRatingUpdate", EventManager.get(RatingUpdateEvent).recycle(rating, curRating));
		if (!event.cancelled)
			curRating = event.rating;
	}

	private function onRatingChange(rating:Rating) {
		if (!hits.exists(rating.name))
			hits.set(rating.name, 0);

		if (Options.ghostTapping) {
			comboBreaks = false;
			for (rating in ratingManager.ratingData)
				comboBreaks = comboBreaks || rating.breaksCombo;
		} else
			comboBreaks = true;
	}

	private function get_health():Float {
		#if ONLINE_ENABLED
		if (online && funkin.online.Online.isConnected() && funkin.online.Online.getRoomState() != null) {
			var h:Dynamic = funkin.online.Online.getRoomState().health;
			if (h != null) return @:bypassAccessor health = FlxMath.bound(cast h + onlineHealthOffset, 0, maxHealth);
		}
		#end
		return health;
	}
	private inline function set_health(v:Float) {
		#if ONLINE_ENABLED
		if (online && funkin.online.Online.isConnected() && funkin.online.Online.getRoomState() != null) {
			var h:Dynamic = funkin.online.Online.getRoomState().health;
			if (h != null) v = cast h;
		}
		#end
		return health = FlxMath.bound(v, 0, maxHealth);
	}
	public function addOnlineHealthDelta(delta:Float) {
		#if ONLINE_ENABLED
		if (online && funkin.online.Online.isConnected() && funkin.online.Online.getRoomState() != null) {
			var h:Dynamic = funkin.online.Online.getRoomState().health;
			if (h != null) {
				onlineHealthOffset += delta;
				@:bypassAccessor health = FlxMath.bound(cast h + onlineHealthOffset, 0, maxHealth);
				return;
			}
		}
		#end
		health += delta;
	}
	private inline function set_maxHealth(v:Float) {
		if (healthBar != null && healthBar.max == maxHealth) healthBar.setRange(healthBar.min, v);
		maxHealth = v;
		health = health;  // running the setter  - Nex
		return maxHealth;
	}

	private inline function get_curStage()
		return stage == null ? "" : stage.stageName;

	private inline function set_curStage(name:String) {
		if (stage != null) stage.stageName = name;
		return name;
	}

	private var __charCallFunc:String = null;
	private var __charCallArgs:Array<Dynamic> = null;
	private var __charCallFn:StrumLine->Void = null;

	public inline function callOnCharacters(func:String, ?parameters:Array<Dynamic>) {
		if (strumLines == null) return;

		if (__charCallFn == null) {
			__charCallFn = function(strLine:StrumLine) {
				if (strLine.characters != null) for (character in strLine.characters)
					if (character != null) character.scripts.call(__charCallFunc, __charCallArgs);
			};
		}

		var prevFunc = __charCallFunc;
		var prevArgs = __charCallArgs;
		__charCallFunc = func;
		__charCallArgs = parameters;
		strumLines.forEachAlive(__charCallFn);
		__charCallFunc = prevFunc;
		__charCallArgs = prevArgs;
	}

	public inline function eventOnCharacters<T:CancellableEvent>(func:String, ?event:T):T {
		if (strumLines == null) return event;

		for (strLine in strumLines.members) {
			if (strLine == null || !strLine.exists || !strLine.alive) continue;
			if (strLine.characters != null) for (character in strLine.characters)
				if (character != null) character.scripts.event(func, event);
		}

		return event;
	}

	public inline function gameAndCharsCall(func:String, ?parameters:Array<Dynamic>, ?charsFunc:String) {
		scripts.call(func, parameters);
		callOnCharacters(charsFunc != null ? charsFunc : func, parameters);
	}

	public function gameAndCharsEvent<T:CancellableEvent>(func:String, ?event:T, ?charsFunc:String):T {
		scripts.event(func, event);
		return eventOnCharacters(charsFunc != null ? charsFunc : func, event);
	}

	@:dox(hide) override public function create()
	{
		if (Note.__customNoteTypeExists != null) Note.__customNoteTypeExists.clear();
		else Note.__customNoteTypeExists = [];

		// SCRIPTING & DATA INITIALIZATION
		#if REGION
		instance = this;

		#if ONLINE_ENABLED
		online = funkin.online.Online.isConnected();
		onlineSID = online ? funkin.online.Online.getSelfSID() : null;
		if (online) {
			var self = funkin.online.Online.getSelf();
			if (self != null) opponentMode = !self.bfSide;
			playCutscenes = false;
			validScore = false;
		}
		#end
		if (FlxG.sound.music != null) FlxG.sound.music.stop();

		PauseSubState.script = Flags.DEFAULT_PAUSE_SCRIPT;
		GameOverSubstate.script = Flags.DEFAULT_GAMEOVER_SCRIPT;
		(scripts = new ScriptPack("PlayState")).setParent(this);

		camGame = camera;
		FlxG.cameras.add(camHUD = new HudCamera(), false);
		camHUD.bgColor.alpha = 0;

		downscroll = Options.downscroll;

		persistentUpdate = true;
		persistentDraw = true;

		if (SONG == null)
			SONG = Chart.parse('tutorial', difficulty = 'normal', variation = null);

		scrollSpeed = SONG.scrollSpeed;

		Conductor.setupSong(SONG);

		detailsText = isStoryMode ? ("Story Mode: " + storyWeek.name) : "Freeplay";

		for (rating in [for (i in ratingManager.ratingData) i.name]) hits.set(rating, 0); // Ensure all keys exist as to prevent null errors.
		if (Options.ghostTapping) {
			comboBreaks = false;
			for (rating in ratingManager.ratingData)
				comboBreaks = comboBreaks || rating.breaksCombo;
		} else
			comboBreaks = true;
		ratingManager.onRatingAdded.add(onRatingChange);
		ratingManager.onRatingRemoved.add(onRatingChange);

		// Checks if cutscene files exists
		var cutscenePath = Paths.script('songs/${SONG.meta.name}/cutscene');
		var endCutscenePath = Paths.script('songs/${SONG.meta.name}/cutscene-end');
		if (Assets.exists(cutscenePath)) cutscene = cutscenePath;
		if (Assets.exists(endCutscenePath)) endCutscene = endCutscenePath;

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		// CHARACTER INITIALIZATION
		#if REGION
		comboGroup = new RotatingSpriteGroup(FlxG.width * 0.55, (FlxG.height * 0.5) - 60);
		comboGroup.maxSize = Flags.DEFAULT_COMBO_GROUP_MAX_SIZE;
		#end

		// CAMERA FOLLOW, SCRIPTS & STAGE INITIALIZATION
		#if REGION
		camFollow = new FlxObject(0, 0, 2, 2);
		add(camFollow);

		cameraFocusOffset = FlxPoint.get();

		if (SONG.stage == null || SONG.stage.trim() == "") SONG.stage = Flags.DEFAULT_STAGE;
		add(stage = new Stage(SONG.stage));

		if (!chartingMode || Options.charterEnablePlaytestScripts) {
			switch(SONG.meta.name) {
				// case "":
					// ADD YOUR HARDCODED SCRIPTS HERE!
				default:
					var normal = 'songs/${SONG.meta.name}/scripts';
					var scriptsFolders:Array<String> = [normal, normal + '/$difficulty/', 'data/charts/', 'songs/'];

					for (folder in scriptsFolders) {
						for (file in Paths.getFolderContent(folder, true, fromMods ? MODS : BOTH)) {
							if (folder == 'data/charts/')
								Logs.warn('data/charts/ is deprecated and will be removed in the future. Please move script $file to songs/', DARKYELLOW, "PlayState");

							addScript(file);
						}
					}

					var songEvents:Array<String> = [];
					for (event in SONG.events) songEvents.pushOnce(event.name);

					for (file in Paths.getFolderContent('data/events/', true, fromMods ? MODS : BOTH)) {
						var fileName:String = CoolUtil.getFilename(file);
						if (EventsData.eventsList.contains(fileName) && songEvents.contains(fileName)) {
							addScript(file);
						}
					}
			}
		}

		add(comboGroup);
		#end

		// PRECACHING
		#if REGION
		for(content in Paths.getFolderContent('images/game/score/', true, BOTH))
			graphicCache.cache(Paths.getPath(content));

		for (i in Flags.DEFAULT_MISS_SOUNDS) {
			FlxSoundData.fromAssetKey(Paths.sound(i), false);
		}
		#end

		// STRUMS & NOTES INITIALIZATION
		#if REGION
		strumLine = new FlxObject(0, 50, FlxG.width, 10);
		strumLine.scrollFactor.set();

		generateSong(SONG);

		for(noteType in SONG.noteTypes) {
			var scriptPath = Paths.script('data/notes/${noteType}');
			if (Assets.exists(scriptPath) && !scripts.contains(scriptPath)) {
				var script = Script.create(scriptPath);
				if (!(script is DummyScript)) {
					scripts.add(script);
					script.load();
				}
			}
		}

		var canCenter:Bool = Options.centeredFields && Flags.ALLOW_CENTERED_FIELDS && !coopMode;
		for(i=>strumLine in SONG.strumLines) {
			if (strumLine == null) continue;

			var chars = [];
			var charPosName:String = strumLine.position == null ? (switch(strumLine.type) {
				case 0: "dad";
				case 1: "boyfriend";
				case 2: "girlfriend";
			}) : strumLine.position;
			if (strumLine.characters != null) for(k=>charName in strumLine.characters) {
				var char = new Character(0, 0, charName, stage.isCharFlipped(stage.characterPoses[charName] != null ? charName : charPosName, strumLine.type == 1));
				stage.applyCharStuff(char, charPosName, k);
				chars.push(char);
			}

			var strOffset:Float = canCenter || strumLine.strumLinePos != null ? (canCenter ? 0.5 : strumLine.strumLinePos) : (strumLine.type == 1 ? 0.75 : 0.25);
			var strScale:Float = strumLine.strumScale != null ? strumLine.strumScale : 1;
			var strSpacing:Float = strumLine.strumSpacing == null ? 1 : strumLine.strumSpacing;
			var keyCount:Int = strumLine.keyCount == null ? 4 : strumLine.keyCount;
			var strXPos:Float = StrumLine.calculateStartingXPos(strOffset, strScale, strSpacing, keyCount);
			var startingPos:FlxPoint = strumLine.strumPos != null ?
				FlxPoint.get(strumLine.strumPos[0] == 0 ? strXPos : strumLine.strumPos[0], strumLine.strumPos[1]) :
				FlxPoint.get(strXPos, this.strumLine.y);
			var strLine = new StrumLine(chars,
				startingPos,
				strumLine.strumScale == null ? 1 : strumLine.strumScale,
				strumLine.type == 2 || (!coopMode && !((strumLine.type == 1 && !opponentMode) || (strumLine.type == 0 && opponentMode))),
				strumLine.type != 1, coopMode ? ((strumLine.type == 1) != opponentMode ? controlsP1 : controlsP2) : controls,
				strumLine.vocalsSuffix
			);
			strLine.cameras = [camHUD];
			strLine.data = strumLine;
			strLine.visible = (strumLine.visible != false && (!canCenter || !strLine.cpu));
			strLine.vocals.group = FlxG.sound.defaultMusicGroup;
			strLine.ID = i;
			strumLines.add(strLine);
		}

		add(strumLines);

		#if ONLINE_ENABLED
		if (online) {
			setupOnlineStrumLines();
			updateOnlineHideGF();
		}
		#end

		splashHandler = new SplashHandler();
		add(splashHandler);

		scripts.set("SONG", SONG);
		scripts.load();
		scripts.call("create");
		#end

		// HUD INITIALIZATION & CAMERA INITIALIZATION
		#if REGION
		var event = EventManager.get(AmountEvent).recycle(null);
		if (!gameAndCharsEvent("onPreGenerateStrums", event).cancelled) {
			generateStrums(event.amount);
			gameAndCharsEvent("onPostGenerateStrums", event);
		}

		for(str in strumLines)
			str.generate(str.data, (chartingMode && Charter.startHere) ? Charter.startTime : null);

		FlxG.camera.follow(camFollow, LOCKON, Flags.DEFAULT_CAMERA_FOLLOW_SPEED);
		FlxG.camera.zoom = defaultCamZoom;
		// camHUD.zoom = defaultHudZoom;

		if (smoothTransitionData != null && smoothTransitionData.stage == curStage) {
			FlxG.camera.scroll.set(smoothTransitionData.camX, smoothTransitionData.camY);
			FlxG.camera.zoom = smoothTransitionData.camZoom;
			camFollow.setPosition(smoothTransitionData.camFollowX, smoothTransitionData.camFollowY);

			if (smoothTransitionData.skipTransIn) MusicBeatState.skipTransIn = true;
		}
		else {
			FlxG.camera.focusOn(camFollow.getPosition(FlxPoint.weak()));
		}

		for (event in SONG.events) {
			if (event.name == "Character Change") {
				final char = event.params[2];

				if (Flags.CHARACTER_CHANGE_FULL_CACHE && event.params[3]) {
					if (!characterChangePool.exists(char)) {
						characterChangePool.set(char, []);
					}
					var strumLine:StrumLine = strumLines.members[event.params[0]];
					var charPosName:String = strumLine.data.position == null ? (switch(strumLine.data.type) {
						case 0: "dad";
						case 1: "boyfriend";
						case 2: "girlfriend";
					}) : strumLine.data.position;
					if ((strumLine.characters[event.params[1]].curCharacter != event.params[2])
						&& (characterChangePool.get(char).length < 1)) {
						var charObj = new Character(0, 0, char, stage.isCharFlipped(stage.characterPoses[char] != null ? char : charPosName, strumLine.data.type == 1));
						charObj.kill();
						characterChangePool.get(char).push(charObj);
					}
				}

				if (!event.params[3] || Character.cachedFrames.exists(char)) continue;

				Character.cacheCharacter(char);
			}
		}

		smoothTransitionData = null;

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);

		healthBarBG = new FlxSprite(0, Std.int(FlxG.height * 0.9)).loadAnimatedGraphic(Paths.image('game/healthBar'));
		healthBarBG.screenCenter(X);
		healthBarBG.x = Std.int(healthBarBG.x);
		healthBarBG.scrollFactor.set();
		add(healthBarBG);

		healthBar = new FlxBar(healthBarBG.x + 4, healthBarBG.y + 4, RIGHT_TO_LEFT, Std.int(healthBarBG.width - 8), Std.int(healthBarBG.height - 8), this,
			'health', 0, maxHealth);
		healthBar.scrollFactor.set();
		var leftColor:Int = dad != null && dad.iconColor != null && Options.colorHealthBar ? dad.iconColor : (opponentMode ? 0xFF66FF33 : 0xFFFF0000);
		var rightColor:Int = boyfriend != null && boyfriend.iconColor != null && Options.colorHealthBar ? boyfriend.iconColor : (opponentMode ? 0xFFFF0000 : 0xFF66FF33); // switch the colors
		healthBar.createFilledBar(leftColor, rightColor);
		add(healthBar);

		if (Flags.DEFAULT_HEALTH != null) health = Flags.DEFAULT_HEALTH;
		else health = maxHealth / 2;
		#if ONLINE_ENABLED
		if (online) onlineHealthOffset = 0;
		#end

		iconArray.push(iconP1 = new HealthIcon(boyfriend != null ? boyfriend.getIcon() : Flags.DEFAULT_HEALTH_ICON, true));
		iconArray.push(iconP2 = new HealthIcon(dad != null ? dad.getIcon() : Flags.DEFAULT_HEALTH_ICON, false));
		for (icon in iconArray) {
			icon.y = healthBar.y - (icon.height / 2);
			add(icon);
		}

		scoreTxt = new FunkinText(healthBarBG.x + 50, healthBarBG.y + 30, Std.int(healthBarBG.width - 100), TEXT_GAME_SCORE.format([songScore]), 16);
		missesTxt = new FunkinText(healthBarBG.x + 50, healthBarBG.y + 30, Std.int(healthBarBG.width - 100), TEXT_GAME_MISSES.format([misses]), 16);
		accuracyTxt = new FunkinText(healthBarBG.x + 50, healthBarBG.y + 30, Std.int(healthBarBG.width - 100), TEXT_GAME_ACCURACY.format(["-%", "(N/A)"]), 16);
		accuracyTxt.addFormat(accFormat, 0, 1);

		for(text in [scoreTxt, missesTxt, accuracyTxt]) {
			text.scrollFactor.set();
			add(text);
		}
		scoreTxt.alignment = RIGHT;
		missesTxt.alignment = CENTER;
		accuracyTxt.alignment = LEFT;
		if (updateRatingStuff != null)
			updateRatingStuff();

		for(e in [healthBar, healthBarBG, iconP1, iconP2, scoreTxt, missesTxt, accuracyTxt])
			e.cameras = [camHUD];
		#end

		startingSong = true;

		super.create();

		for (s in introSprites) if (s != null) graphicCache.cache(Paths.image(s));
		for (s in introSounds) if (s != null) FlxSoundData.fromAssetKey(Paths.sound(s));

		if (chartingMode) {
			if (Flags.CHANGE_WINDOW_TITLE_PLAYSTATE) {
				WindowUtils.prefix = Charter.undos.unsaved ? Flags.UNDO_PREFIX : "";
				WindowUtils.suffix = TU.translate("playtesting.chartPlaytesting");
			}

			SaveWarning.showWarning = Charter.undos.unsaved;
			SaveWarning.selectionClass = CharterSelection;
			SaveWarning.warningFunc = saveWarn;
			SaveWarning.saveFunc = () -> Charter.saveEverything(false);
		}
	}

	@:dox(hide) public override function createPost() {
		#if ONLINE_ENABLED
		if (online) {
			inCutscene = true;
			onlineWaitingForStart = true;
			setupOnlineMessages();
		} else
		#end
		startCutscene("", cutscene, null, true);
		super.createPost();

		updateDiscordPresence();

		// Make icons appear in the correct spot during cutscenes
		healthBar.update(0);
		if (updateIconPositions != null && Flags.ICONS_AUTOPOSITION)
			updateIconPositions();

		__updateNote_event = EventManager.get(NoteUpdateEvent);

		gameAndCharsCall("postCreate", null, "gamePostCreate");

		#if ONLINE_ENABLED
		if (online) {
			funkin.online.OnlineClient.sendStatus("In-Game");
			onlineCam = new FlxCamera();
			onlineCam.bgColor.alpha = 0;
			FlxG.cameras.add(onlineCam, false);

			onlineReadyText = new FunkinText(0, 230, FlxG.width, "", 22);
			onlineReadyText.alignment = CENTER;
			onlineReadyText.scrollFactor.set();
			onlineReadyText.cameras = [onlineCam];
			add(onlineReadyText);

			onlineChatBox = new funkin.online.ChatBox(onlineCam, null, 150);
			add(onlineChatBox);

			onlineLeavePie = new funkin.online.LeavePie(function() {
				if (FlxG.keys.pressed.F1) {
					funkin.online.OnlineClient.leave("Left the room");
					FlxG.switchState(new funkin.menus.OnlineMenuState());
				} else {
					funkin.online.OnlineClient.send("requestEndSong");
				}
			});
			onlineLeavePie.cameras = [onlineCam];
			add(onlineLeavePie);
		}
		#end
	}

	/**
	 * Function used to update Discord Presence.
	 *
	 * This function is dynamic, which means you can do `updateDiscordPresence = function() {}` in scripts.
	 */
	public dynamic function updateDiscordPresence()
		DiscordUtil.call("onPlayStateUpdate", []);

	/**
	 * Starts a cutscene.
	 * @param prefix Custom prefix. Using `midsong-` will require you to for example rename your video cutscene to `songs/song/midsong-cutscene.mp4` instead of `songs/song/cutscene.mp4`
	 * @param cutsceneScriptPath Optional: Custom script path.
	 * @param callback Callback called after the cutscene ended. If equals to `null`, `startCountdown` will be called.
	 * @param checkSeen Bool that by default is false, if true and `seenCutscene` is also true, it won't play the cutscene but directly call `callback` (PS: `seenCutscene` becomes true if the cutscene gets played and `checkSeen` was true)
	 * @param canSkipTransIn Bool that by default is true makes the in transition skip on certain types of cutscenes like dialogues.
	 */
	public function startCutscene(prefix:String = "", ?cutsceneScriptPath:String, ?callback:Void->Void, checkSeen:Bool = false, canSkipTransIn:Bool = true) {
		if (callback == null) callback = startCountdown;
		if ((checkSeen && seenCutscene) || !playCutscenes) {
			callback();
			return;
		}

		var songName = SONG.meta.name;

		if (cutsceneScriptPath == null)
			cutsceneScriptPath = Paths.script('songs/$songName/${prefix}cutscene');

		inCutscene = true;
		var videoCutscene = Paths.video('$songName-${prefix}cutscene');
		var videoCutsceneAlt = Paths.file('songs/$songName/${prefix}cutscene.${Flags.VIDEO_EXT}');
		var dialogue = Paths.file('songs/$songName/${prefix}dialogue.xml');
		persistentUpdate = true;
		var toCall:Void->Void = function() {
			if(checkSeen) seenCutscene = true;
			callback();
		}

		if (cutsceneScriptPath != null && Assets.exists(cutsceneScriptPath)) {
			openSubState(new ScriptedCutscene(cutsceneScriptPath, toCall));
		} else if (Assets.exists(dialogue)) {
			if (canSkipTransIn) MusicBeatState.skipTransIn = true;
			openSubState(new DialogueCutscene(dialogue, toCall));
		} else if (Assets.exists(videoCutsceneAlt)) {
			if (canSkipTransIn) MusicBeatState.skipTransIn = true;
			persistentUpdate = false;
			openSubState(new VideoCutscene(videoCutsceneAlt, toCall));
			persistentDraw = false;
		} else if (Assets.exists(videoCutscene)) {
			if (canSkipTransIn) MusicBeatState.skipTransIn = true;
			persistentUpdate = false;
			openSubState(new VideoCutscene(videoCutscene, toCall));
			persistentDraw = false;
		} else
			callback();
	}

	@:dox(hide) public function startCountdown():Void
	{
		if (!_startCountdownCalled) {
			_startCountdownCalled = true;
			inCutscene = false;

			if (gameAndCharsEvent("onStartCountdown", new CancellableEvent()).cancelled) return;
		}

		startedCountdown = true;
		Conductor.songPosition = 0;
		Conductor.songPosition -= Conductor.crochet * introLength - Conductor.songOffset;

		// prepare the soudns!!
		final time = (chartingMode && Charter.startHere) ? Charter.startTime : 0.0;
		inst.prepare(time);
		vocals.prepare(time);
		for (strumLine in strumLines.members) strumLine.vocals.prepare(time);

		if(introLength > 0) {
			var swagCounter:Int = 0;
			startTimer = new FlxTimer().start(Conductor.crochet / 1000, (tmr:FlxTimer) -> {
				countdown(swagCounter++);
			}, introLength);
		}
		gameAndCharsCall("onPostStartCountdown");
	}

	/**
	 * Creates a fake countdown.
	 */
	public function countdown(swagCounter:Int) {
		var event:CountdownEvent = gameAndCharsEvent("onCountdown", EventManager.get(CountdownEvent).recycle(
			swagCounter,
			1,
			introSounds[swagCounter],
			introSprites[swagCounter],
			0.6, true, null, null, null));

		var countdown:Countdown = new Countdown({
			event: event,
			enabled: true,
			playSound: true,
			animationPreset: DEFAULT,
			duration: (Conductor.crochet / 1000),
			speed: 1.0
		});
		countdown.scrollFactor.set();

		add(countdown);

		gameAndCharsEvent("onPostCountdown", event);
	}

	@:dox(hide) function startSong():Void
	{
		gameAndCharsCall("onSongStart");
		startingSong = false;

		inst.onComplete = endSong;

		Conductor.songPosition = (chartingMode && Charter.startHere) ? Charter.startTime : 0.0;
		resyncVocals();

		updateDiscordPresence();

		gameAndCharsCall("onStartSong");
	}

	public override function destroy() {
		var notNull = stage != null;
		if (notNull) PlayState.instance.gameAndCharsCall("onStageDestroy", [stage]);
		scripts.call("destroy");

		for (g in __cachedGraphics) g.decrementUseCount();

		if (notNull) {
			stage.destroySilently();
			remove(stage, true);
		}

		cameraFocusOffset.put();

		Character.clearCache();

		scripts = FlxDestroyUtil.destroy(scripts);

		super.destroy();

		if (Flags.CHANGE_WINDOW_TITLE_PLAYSTATE) WindowUtils.resetAffixes();
		SaveWarning.reset();

		#if ONLINE_ENABLED
		if (online) funkin.online.Online.clearListeners();
		#end
		instance = null;

		if (Note.__customNoteTypeExists != null) Note.__customNoteTypeExists.clear();
		else Note.__customNoteTypeExists = [];
	}

	@:dox(hide) @:deprecated("scrollSpeedTween is deprecated, use eventsTween['scrollSpeed'] instead")
	public var scrollSpeedTween(get, set):FlxTween;
	private inline function get_scrollSpeedTween() return eventsTween.get("scrollSpeed");
	private inline function set_scrollSpeedTween(val:FlxTween) {eventsTween.set("scrollSpeed", val); return val;}
	// End of backwards compat

	@:dox(hide) private function generateSong(?songData:ChartData):Void
	{
		if (songData == null) songData = SONG;

		var foundCam = false;
		var foundSigs = Flags.FORCE_CAM_ZOOM_EVERY_MEASURE || songData.meta.beatsPerMeasure.getDefault(4) != 4 || songData.meta.stepsPerBeat.getDefault(4) != 4;

		if (events == null) events = [];
		else events = [
			for (e in songData.events) {
				switch (e.name) {
					case "Camera Movement": if (!foundCam && e.time < 10) {
						foundCam = true;
						executeEvent(e);
					}
					case "Time Signature Change": if (!foundSigs && (e.params[0] != 4 || e.params[1] != 4)) {
						foundSigs = true;
					}
				}
				e;
			}
		];

		if (!foundSigs) {
			camZoomingInterval = 4;
			camZoomingEvery = BEAT;
		}

		events.sort(function(p1, p2) {
			return FlxSort.byValues(FlxSort.DESCENDING, p1.time, p2.time);
		});

		curSong = songData.meta.name.toLowerCase();
		curSongID = curSong.replace(" ", "-");

		FlxG.sound.setMusic(inst = FlxG.sound.load(Paths.inst(SONG.meta.name, difficulty, SONG.meta.instSuffix)));
		if (inst.data != null) inst.data.volume = SONG.meta.volume;

		var vocalsPath = Paths.voices(SONG.meta.name, difficulty, SONG.meta.vocalsSuffix);
		if (SONG.meta.needsVoices && Assets.exists(vocalsPath))
		{
			vocals = FlxG.sound.load(Options.streamedVocals ? vocalsPath : FlxSoundData.fromAssetKey(vocalsPath, false));
			if (vocals.data != null) vocals.data.volume = SONG.meta.volume;
		}
		else
		{
			vocals = FlxG.sound.list.recycle(FlxSound);
			vocals.alive = vocals.exists = true;
		}

		FlxG.sound.defaultMusicGroup.add(vocals);
		vocals.persist = false;

		generatedMusic = true;
	}

	@:dox(hide) function sortByShit(Obj1:Note, Obj2:Note):Int {
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);
	}

	/**
	 * Resets the positioning and visibility of all the strumlines.
	 * @param canCenter Whether or not the strumlines will be centered when resetting, similar to starting a song with `Options.centeredFields` on.
	 */
	public function resetStrumlinePositions(?canCenter:Bool = false):Void {
		// NOTE TO ANY CONTRIBUTORS: DO NOT FORCE `canCenter`! THIS IS A MODDING UTILITY IN CASE THE POSITIONING OF THE STRUMLINES FULLY MATTER TO A SCRIPT/SONG!

		strumLine.setPosition(0, 50); // just in case.

		for (strLine in strumLines.members) {
			var strumLine = strLine.data;

			var strOffset:Float = canCenter || strumLine.strumLinePos != null ? (canCenter ? 0.5 : strumLine.strumLinePos) : (strumLine.type == 1 ? 0.75 : 0.25);
			var strScale:Float = strumLine.strumScale != null ? strumLine.strumScale : 1;
			var strSpacing:Float = strumLine.strumSpacing == null ? 1 : strumLine.strumSpacing;
			var keyCount:Int = strumLine.keyCount == null ? 4 : strumLine.keyCount;
			var strXPos:Float = StrumLine.calculateStartingXPos(strOffset, strScale, strSpacing, keyCount);

			strLine.startingPos.set(
				(strumLine.strumPos != null && strumLine.strumPos[0] != 0) ? strumLine.strumPos[0] : strXPos,
				strumLine.strumPos != null ? strumLine.strumPos[1] : this.strumLine.y
			);
			strLine.resetStrumPositions();
			strLine.visible = (strumLine.visible != false && (!canCenter || !strLine.cpu));
		}
	}

	@:dox(hide)
	private inline function generateStrums(amount:Null<Int> = null):Void {
		for(p in strumLines) {
			var kc = amount != null ? amount : p.data.keyCount;
			p.generateStrums(kc);
		}
	}

	@:dox(hide)
	override function openSubState(SubState:FlxSubState)
	{
		var event = gameAndCharsEvent("onSubstateOpen", EventManager.get(StateEvent).recycle(SubState));

		if (!postCreated)
			MusicBeatState.skipTransIn = true;

		if (event.cancelled) return;

		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				for (strumLine in strumLines.members) strumLine.vocals.pause();
				FlxG.sound.music.pause();
				vocals.pause();
			}

			if (startTimer != null && !startTimer.finished)
				startTimer.active = false;
		}

		super.openSubState(event.substate is FlxSubState ? cast event.substate : SubState);
	}

	@:dox(hide)
	override function closeSubState()
	{
		var event = gameAndCharsEvent("onSubstateClose", EventManager.get(StateEvent).recycle(subState));
		if (event.cancelled) return;
		#if ONLINE_ENABLED
		if (online) onlinePaused = false;
		#end

		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong)
			{
				resyncVocals();
			}

			if (startTimer != null && !startTimer.finished)
				startTimer.active = true;
			paused = false;

			updateDiscordPresence();
		}

		super.closeSubState();
	}

	/**
	 * Returns the Discord RPC icon.
	 */
	public inline function getIconRPC():String
		return SONG.meta.icon;

	@:dox(hide)
	override public function onFocus():Void
	{
		gameAndCharsCall("onFocus");
		updateDiscordPresence();
		super.onFocus();
	}

	@:dox(hide)
	override public function onFocusLost():Void
	{
		gameAndCharsCall("onFocusLost");
		updateDiscordPresence();
		super.onFocusLost();
	}

	/**
	 * Resyncs vocals and play the song without checking
	 */
	public function resyncVocals():Void
	{
		final time = Conductor.songPosition + Conductor.songOffset;
		final arr = [inst.prepare(time), vocals.prepare(time)];
		for (strumLine in strumLines.members) arr.push(strumLine.vocals.prepare(time));
		FlxSound.playSounds(arr);

		gameAndCharsCall("onVocalsResync");
	}

	@:dox(hide)
	function checkDesyncVocals():Void
	{
		final instTime = FlxG.sound.music.getActualTime();
		var isOffsync = vocals.loaded && Math.abs(instTime - vocals.getActualTime()) > Flags.VOCAL_OFFSET_VIOLATION_THRESHOLD;

		if (vocals.loaded && Math.abs(instTime - vocals.getActualTime()) > Flags.VOCAL_OFFSET_VIOLATION_THRESHOLD)
			resyncVocals();
		else {
			for (strumLine in strumLines.members) {
				if (strumLine.vocals.loaded && Math.abs(instTime - strumLine.vocals.getActualTime()) > Flags.VOCAL_OFFSET_VIOLATION_THRESHOLD) {
					resyncVocals();
					break;
				}
			}
		}
	}


	/**
	 * Pauses the game.
	 */
	public function pauseGame() {
		var e = gameAndCharsEvent("onGamePause", EventManager.get(PauseGameEvent).recycle([], allowGitaroo));
		if (e.cancelled) return;

		#if ONLINE_ENABLED
		if (online) {
			if (onlinePaused || subState is PauseSubState) return;
			onlinePaused = true;
			if (onlineLastHold) {
				onlineLastHold = false;
				funkin.online.OnlineClient.send("noteHold", false);
			}
			openSubState(new PauseSubState(["Resume", "Exit to lobby", "Leave room"], function(ev:funkin.backend.scripting.events.NameEvent) {
				if (ev.name == "Exit to lobby") {
					ev.cancelled = true;
					funkin.online.OnlineClient.send("requestEndSong");
					if (subState != null) closeSubState();
					else onlinePaused = false;
				} else if (ev.name == "Leave room") {
					ev.cancelled = true;
					if (subState != null) closeSubState();
					else onlinePaused = false;
					funkin.online.OnlineClient.leave("Left the room");
					FlxG.switchState(new funkin.menus.OnlineMenuState());
				}
			}, e.excludeList, true));
			updateDiscordPresence();
			return;
		}
		#end

		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		// 1 / 1000 chance for Gitaroo Man easter egg
		if (!chartingMode && e.allowGitaroo && FlxG.random.bool(Flags.GITAROO_CHANCE))
		{
			// gitaroo man easter egg
			FlxG.switchState(new GitarooPause());
		}
		else {
			openSubState(new PauseSubState(null, null, e.excludeList));
		}

		updateDiscordPresence();
	}

	public function saveWarn(closingWindow:Bool = true) {
		persistentUpdate = false;
		paused = true;

		var state:FlxState = FlxG.state;
		if (FlxG.state.subState != null)
			state = FlxG.state.subState;

		state.openSubState(new PlaytestingWarningSubstate(closingWindow, [
			{
				label: closingWindow ? TU.translate("playtesting.exitGame") : TU.translate("playtesting.exitToMenu"),
				color: 0xFF0000,
				onClick: function(_) {
					if (!closingWindow) {
						if (SaveWarning.selectionClass != null) FlxG.switchState(Type.createInstance(SaveWarning.selectionClass, []));
					} else {
						WindowUtils.preventClosing = false; WindowUtils.resetClosing();
						openfl.system.System.exit(0);
					}
				}
			},
			{
				label: closingWindow ? TU.translate("playtesting.saveAndExitGame") : TU.translate("playtesting.saveAndExitToMenu"),
				color: 0xFFFF00,
				onClick: function(_) {
					if (SaveWarning.saveFunc != null) SaveWarning.saveFunc();
					if (!closingWindow) {
						if (SaveWarning.selectionClass != null) FlxG.switchState(Type.createInstance(SaveWarning.selectionClass, []));
					} else {
						WindowUtils.preventClosing = false; WindowUtils.resetClosing();
						openfl.system.System.exit(0);
					}
				}
			},
			{
				label: TU.translate("playtesting.cancel"),
				color: 0xFFFFFF,
				onClick: function (_) {
					if (closingWindow) WindowUtils.resetClosing();
				}
			}
		]));
	}

	dynamic function updateIconPositions() {
		var iconOffset = Flags.ICON_OFFSET;
		var healthBarPercent = healthBar.percent;

		var center:Float = healthBar.x + healthBar.width * FlxMath.remapToRange(healthBarPercent, 0, 100, 1, 0);

		iconP1.x = center - iconOffset;
		iconP2.x = center - (iconP2.width - iconOffset);

		iconP1.health = healthBarPercent / 100;
		iconP2.health = 1 - (healthBarPercent / 100);
	}

	// bypass the caching in FormatUtil by doing it manually so its faster
	private var TEXT_GAME_SCORE = TU.getRaw("game.score");
	private var TEXT_GAME_MISSES = TU.getRaw("game.misses");
	private var TEXT_GAME_COMBOBREAKS = TU.getRaw("game.comboBreaks");
	private var TEXT_GAME_ACCURACY = TU.getRaw("game.accuracy");

	private var ratingStuffValid:Bool = false;
	private var cachedScore:Int = 0;
	private var cachedMisses:Int = 0;
	private var cachedComboBreaks:Bool = false;
	private var cachedAccuracy:Float = 0;
	private var cachedRating:ComboRating = null;
	private var scoreStr:String = null;
	private var missesStr:String = null;
	private var accuracyStr:String = null;

	dynamic function updateRatingStuff() {
		if (curRating == null)
			curRating = new ComboRating(0, "[N/A]", 0xFF888888);

		if (!ratingStuffValid || cachedScore != songScore) {
			cachedScore = songScore;
			scoreStr = TEXT_GAME_SCORE.format([songScore]);
		}
		scoreTxt.text = scoreStr;

		if (!ratingStuffValid || cachedMisses != misses || cachedComboBreaks != comboBreaks) {
			cachedMisses = misses;
			cachedComboBreaks = comboBreaks;
			missesStr = (comboBreaks ? TEXT_GAME_COMBOBREAKS : TEXT_GAME_MISSES).format([misses]);
		}
		missesTxt.text = missesStr;

		var curAccuracy = accuracy;
		if (!ratingStuffValid || cachedRating != curRating || cachedAccuracy != curAccuracy) {
			cachedRating = curRating;
			cachedAccuracy = curAccuracy;
			accuracyStr = TEXT_GAME_ACCURACY.format([curAccuracy < 0 ? "-%" : '${CoolUtil.quantize(curAccuracy * 100, 100)}%', curRating.rating]);
		}

		@:privateAccess {
			accFormat.format.color = curRating.color;
			accuracyTxt.text = accuracyStr;

			for (i => frmtRange in accuracyTxt._formatRanges) if (frmtRange.format == accFormat) {
				accuracyTxt._formatRanges[i].range.start = accuracyTxt.text.length - curRating.rating.length;
				accuracyTxt._formatRanges[i].range.end = accuracyTxt.text.length;
				break;
			}
		}

		if (Flags.RECENTER_SCORE_TEXTS) {
			final half = (missesTxt.fieldWidth - missesTxt.textField.textWidth) * 0.5 - 12;
			accuracyTxt.x = healthBarBG.x + 50 - Math.max(0, accuracyTxt.textField.textWidth - half);
			scoreTxt.x = healthBarBG.x + 50 + Math.max(0, scoreTxt.textField.textWidth - half);
		}

		ratingStuffValid = true;
	}

	@:dox(hide)
	override public function update(elapsed:Float)
	{
		scripts.callOne("update", elapsed);

		if (inCutscene) {
			#if ONLINE_ENABLED
			if (online && onlineWaitingForStart) updateOnlineWaiting(elapsed);
			#end
			super.update(elapsed);
			scripts.callOne("postUpdate", elapsed);
			#if ONLINE_ENABLED
			updateOnlineCharacterSync();
			#end
			return;
		}

		if (updateRatingStuff != null)
			updateRatingStuff();

		if (canAccessDebugMenus && chartingMode && controls.DEV_ACCESS)
			FlxG.switchState(new funkin.editors.charter.Charter(SONG.meta.name, difficulty, variation, false));

		if (Options.camZoomOnBeat && camZooming) {
			var beat = Conductor.getBeats(camZoomingEvery, camZoomingInterval, camZoomingOffset);
			if (camZoomingLastBeat != beat) {
				camZoomingLastBeat = beat;

				doBopZoom();
			}
		}

		if (doIconBop)
			for (icon in iconArray)
				if (icon.updateBump != null)
					icon.updateBump();

		if (updateIconPositions != null)
			updateIconPositions();

		if (startingSong) {
			if (startedCountdown && (Conductor.songPosition += Conductor.songOffset + elapsed * 1000) >= 0.0) {
				startSong();
			}
		}
		else if (FlxG.sound.music != null && (__vocalSyncTimer -= elapsed) < 0) {
			__vocalSyncTimer = 1.0;
			checkDesyncVocals();
		}

		while(events.length > 0 && events.last().time <= Conductor.songPosition)
			executeEvent(events.pop());

		#if ONLINE_ENABLED
		var __chatFocused:Bool = onlineChatBox != null && onlineChatBox.focused;
		var __chatConsumedPause:Bool = onlineChatBox != null && onlineChatBox.consumedPause;
		if (onlineChatBox != null) onlineChatBox.consumedPause = false;
		if (controls.PAUSE && startedCountdown && canPause && !onlinePaused && !__chatFocused && !__chatConsumedPause)
			pauseGame();
		#else
		if (controls.PAUSE && startedCountdown && canPause)
			pauseGame();
		#end

		if (generatedMusic)
			moveCamera();

		if (camZooming)
			updateCamZoom();

		// RESET = Quick Game Over Screen
		#if ONLINE_ENABLED
		if (startedCountdown && controls.RESET && !online)
		#else
		if (startedCountdown && controls.RESET)
		#end
			gameOver();

		#if ONLINE_ENABLED
		if (!online) {
			if (health <= 0 && canDie)
				gameOver(boyfriend);
			else if (health >= maxHealth && canDadDie)
				gameOver(dad);
		}

		if (online && !inCutscene) {
			if (!onlinePaused && !__chatFocused) updateOnlineHold();
			updateOnlineHideGF();
			updateOnlineScoreboard(elapsed);
		}
		if (!inCutscene && !onlinePaused && !__chatFocused) {
			if (controls.TAUNT) {
				var altSuffix = FlxG.keys.pressed.ALT ? '-alt' : '';
				var tauntAnim = 'taunt' + altSuffix;
				for (char in getOnlineLocalActingCharacters()) char.playAnim(tauntAnim, true);
				if (online) funkin.online.OnlineClient.send("charPlay", [tauntAnim]);
			}
		}
		#else
		if (health <= 0 && canDie)
			gameOver(boyfriend);
		else if (health >= maxHealth && canDadDie)
			gameOver(dad);
		#end

		if (!inCutscene) {
			#if ONLINE_ENABLED
			if (onlinePaused || __chatFocused) {
				// Keep notes moving while paused/typing in chat, only block player input.
				for (line in strumLines.members) if (line != null) line.updateNotes();
			} else
			#end
				keyShit();
		}

		#if debug
		if (generatedMusic && FlxG.keys.justPressed.ONE)
			endSong();
		#end

		super.update(elapsed);

		scripts.callOne("postUpdate", elapsed);
		#if ONLINE_ENABLED
		updateOnlineCharacterSync();
		#end
	}

	override function draw() {
		var e = scripts.event("draw", EventManager.get(DrawEvent).recycle());
		if (!e.cancelled)
			super.draw();
		scripts.event("postDraw", e);
	}

	@:dox(hide)
	private inline function updateCamZoom() {
		if (useCamZoomMult) {
			camZoomingMult = lerp(camZoomingMult, defaultZoom, camZoomLerp) - defaultZoom;
			FlxG.camera.zoomMultiplier = camZoomingMult * camGameZoomMult + defaultZoom;
			camHUD.zoomMultiplier = camZoomingMult * camHUDZoomMult + defaultZoom;
			camZoomingMult += defaultZoom;
		}
		FlxG.camera.zoom = lerp(FlxG.camera.zoom, defaultCamZoom, camGameZoomLerp);
		camHUD.zoom = lerp(camHUD.zoom, defaultHudZoom, camHUDZoomLerp);
	}

	public function doBopZoom()
	{
		var event:BopZoomEvent = EventManager.get(BopZoomEvent).recycle(useCamZoomMult, maxCamZoomMult, camZoomingStrength);
		gameAndCharsEvent("onBopZoom", event);

		if (event.cancelled)
		{
			gameAndCharsEvent("onPostBopZoom", event);
			return;
		}

		if (event.useZoomMultiplier) {
			if (camZoomingMult < event.maxZoomMultiplier)
				camZoomingMult += event.zoomStrength;
		}
		else if (FlxG.camera.zoom < maxCamZoom) {
			FlxG.camera.zoom += camGameZoomMult * event.zoomStrength;
			camHUD.zoom += camHUDZoomMult * event.zoomStrength;
		}

		gameAndCharsEvent("onPostBopZoom", event);
	}

	@:noCompletion @:dox(hide) private var __camPos:FlxPoint = FlxPoint.get();
	@:noCompletion @:dox(hide) private var __camPosData:CamPosData = null;
	public function moveCamera() if (strumLines.members[curCameraTarget] != null) {
		if (__camPosData == null) __camPosData = new CamPosData(__camPos, 0);

		__camPos.set(0, 0);
		var data:CamPosData = getStrumlineCamPos(curCameraTarget, __camPos, true, false, __camPosData);
		data.pos.add(cameraFocusOffset.x, cameraFocusOffset.y);

		if (data.amount > 0) {
			var event = gameAndCharsEvent("onCameraMove", EventManager.get(CamMoveEvent).recycle(data.pos, strumLines.members[curCameraTarget], data.amount));
			if (!event.cancelled)
				camFollow.setPosition(event.position.x, event.position.y);
		}
	}

	/**
	 * Returns the camera position of the specified strumline.
	 * @param strumLine The strumline to get the camera position of.
	 * @param pos The position to put the camera position in. If `null`, a new FlxPoint will be created.
	 * @param ignoreInvisible Whenever invisible characters should be ignored.
	 * @param ignoreInactive Whether inactive characters should be ignored.
	 * @param out If provided, fills and returns this instance instead of allocating a new one. The caller keeps ownership of `pos` (don't put it back to the pool).
	**/
	public inline function getStrumlineCamPos(strumLine:Int, ?pos:FlxPoint = null, ?ignoreInvisible:Bool = true, ?ignoreInactive = false, ?out:CamPosData = null):CamPosData {
		return getCharactersCamPos(strumLines.members[strumLine].characters, pos, ignoreInvisible, ignoreInactive, out);
	}

	/**
	 * Returns the camera position of the specified characters.
	 * @param chars The characters to get the camera position of.
	 * @param pos The position to put the camera position in. If `null`, a new FlxPoint will be created.
	 * @param ignoreInvisible Whenever invisible characters should be ignored.
	 * @param ignoreInactive Whether inactive characters should be ignored.
	 * @param out If provided, fills and returns this instance instead of allocating a new one. The caller keeps ownership of `pos` (don't put it back to the pool).
	**/
	public dynamic function getCharactersCamPos(chars:Array<Character>, ?pos:FlxPoint = null, ?ignoreInvisible:Bool = true, ?ignoreInactive = false, ?out:CamPosData = null):CamPosData {
		if (pos == null) pos = FlxPoint.get();
		var amount:Int = 0;
		final cpos = FlxPoint.get();
		for(c in chars) {
			if (c == null) continue;

			if (Flags.USE_LEGACY_CHARACTERS_CAM_POS) {
				if (c == null || (ignoreInactive && !c.visible)) continue;
			}
			else if (c == null || (ignoreInvisible && (c.alpha <= 0 || !c.visible)) || (ignoreInactive && !c.active)) continue;
			c.__getCameraPositionInto(cpos);
			pos.x += cpos.x;
			pos.y += cpos.y;
			amount++;
		}
		cpos.put();
		if (amount > 0) {
			pos.x /= amount;
			pos.y /= amount;
		}

		if (out == null)
			return new CamPosData(pos, amount);

		out.pos = pos;
		out.amount = amount;
		return out;
	}


	public var eventsTween:Map<String, FlxTween> = [];
	public var characterChangePool:Map<String, Dynamic> = [];

	public function executeEvent(event:ChartEvent) @:privateAccess {
		if (event == null || event.params == null) return;

		var e = EventManager.get(EventGameEvent).recycle(event);
		gameAndCharsEvent("onEvent", e);
		if (e.cancelled) return;
		var event = e.event;

		switch(event.name) {
			case "HScript Call":
				var scriptPacks:Array<ScriptPack> = [scripts, stateScripts];
				for (strLine in strumLines.members) for (char in strLine.characters) scriptPacks.push(char.scripts);
				var args:Array<String> = event.params[1].split(',');

				for (pack in scriptPacks) {
					pack.call(event.params[0], args);
					//public functions
					if (pack.publicVariables.exists(event.params[0])) {
						var func = pack.publicVariables.get(event.params[0]);
						if (func != null && Reflect.isFunction(func))
							UnsafeReflect.callMethodSafe(null, func, args);
					}
				}

				//static functions
				if (Script.staticVariables.exists(event.params[0])) {
					var func = Script.staticVariables.get(event.params[0]);
					if (func != null && Reflect.isFunction(func))
						UnsafeReflect.callMethodSafe(null, func, args);
				}
			case "Camera Movement":
				var tween = eventsTween.get("cameraMovement");
				if (tween != null) {
					if (tween.onComplete != null) tween.onComplete(tween);
					tween.cancel();
				}

				curCameraTarget = event.params[0];

				cameraFocusOffset.set(event.params[5], event.params[6]);

				moveCamera();

				if (strumLines.members[curCameraTarget] != null) {
					if (event.params[1] == false) FlxG.camera.snapToTarget();
					else if (event.params[3] != null && event.params[3] != "CLASSIC") {  // making more nullchecks in this event because of the default save value being false  - Nex
						var oldFollow = FlxG.camera.followEnabled;
						FlxG.camera.followEnabled = false;
						eventsTween.set("cameraMovement", FlxTween.tween(FlxG.camera.scroll, {x: camFollow.x - FlxG.camera.width * 0.5, y: camFollow.y - FlxG.camera.height * 0.5},
							(Conductor.stepCrochet / 1000) * (event.params[2] == null ? 4 : event.params[2]), {
								ease: CoolUtil.flxeaseFromString(event.params[3], event.params[4]),
								onComplete: (_) -> FlxG.camera.followEnabled = oldFollow
							})
						);
					}
				}
			case "Camera Position":
				var tween = eventsTween.get("cameraMovement");
				if (tween != null) {
					if (tween.onComplete != null) tween.onComplete(tween);
					tween.cancel();
				}

				curCameraTarget = -1;
				var isOffset = event.params[6] == true;
				camFollow.setPosition(isOffset ? (camFollow.x + event.params[0]) : event.params[0], isOffset ? (camFollow.y + event.params[1]) : event.params[1]);

				if (event.params[2] == false) FlxG.camera.snapToTarget();
				else if (event.params[4] != null && event.params[4] != "CLASSIC") {
					var oldFollow = FlxG.camera.followEnabled;
					FlxG.camera.followEnabled = false;
					eventsTween.set("cameraMovement", FlxTween.tween(FlxG.camera.scroll, {x: camFollow.x - FlxG.camera.width * 0.5, y: camFollow.y - FlxG.camera.height * 0.5},
						(Conductor.stepCrochet / 1000) * (event.params[3] == null ? 4 : event.params[3]), {
							ease: CoolUtil.flxeaseFromString(event.params[4], event.params[5]),
							onComplete: (_) -> FlxG.camera.followEnabled = oldFollow
						})
					);
				}
			case "Add Camera Zoom":
				var camera:FlxCamera = event.params[1] == "camHUD" ? camHUD : camGame;
				camera.zoom += event.params[0];
			case "Camera Bop":
				if (Options.camZoomOnBeat) {
					if (useCamZoomMult) {
						camZoomingMult += event.params[0];
					} else {
						FlxG.camera.zoom += event.params[0] * camZoomingStrength;
						camHUD.zoom += event.params[0] * camZoomingStrength;
					}
				}
			case "Camera Zoom":
				var cam = event.params[2] == "camHUD" ? camHUD : camGame;
				var name = (event.params[2] == "camHUD" ? "camHUD" : "camGame") + ".zoom";  // avoiding having different values from these 2  - Nex
				var tween = eventsTween.get(name);
				if (tween != null) tween.cancel();

				var finalZoom:Float = event.params[1] * (event.params[6] == 'direct' ? FlxCamera.defaultZoom : stage.defaultZoom);
				if (event.params[7] == true) finalZoom *= cam.zoom;

				if (event.params[0] == false) {
					cam.zoom = finalZoom;
					if (cam == camHUD) defaultHudZoom = finalZoom;
					else defaultCamZoom = finalZoom;
				} else if (event.params[4] == "CLASSIC") {
					if (cam == camHUD) defaultHudZoom = finalZoom;
					else defaultCamZoom = finalZoom;
				} else
					eventsTween.set(name, FlxTween.tween(cam, {zoom: finalZoom}, (Conductor.stepCrochet / 1000) * event.params[3], {ease: CoolUtil.flxeaseFromString(event.params[4], event.params[5]), onUpdate: function(_) {
						if (cam == camHUD) defaultHudZoom = cam.zoom;
						else defaultCamZoom = cam.zoom;
					}, onComplete: _ -> {
						if (cam == camHUD) defaultHudZoom = finalZoom;
						else defaultCamZoom = finalZoom;
					}}));
			case "Camera Modulo Change":
				camZoomingInterval = event.params[0];
				camZoomingStrength = event.params[1];
				if (event.params[2] != null) camZoomingEvery = switch (event.params[2].toUpperCase()) {
					case "STEP": STEP;
					case "MEASURE": MEASURE;
					default: BEAT;
				}
				if (event.params[3] != null) camZoomingOffset = event.params[3];
			case "Camera Flash":
				var camera:FlxCamera = event.params[3] == "camHUD" ? camHUD : camGame;

				if (event.params[0]) // reversed
					camera.fade(event.params[1], (Conductor.stepCrochet / 1000) * event.params[2], false, () -> {camera._fxFadeAlpha = 0;}, true);
				else // Not Reversed
					camera.flash(event.params[1], (Conductor.stepCrochet / 1000) * event.params[2], null, true);
			case "BPM Change": // automatically handled by conductor
			case "Character Change":
				if (strumLines.members[event.params[0]].characters[event.params[1]].curCharacter != event.params[2]) {
					final strumLine = strumLines.members[event.params[0]];
					final __cacheData:Dynamic = characterChangePool.get(event.params[2]);
					var __chosenChar:Character = null;
					if (__cacheData != null) {
						var i:Int = 0;
						while (i < __cacheData.length) {
							final c = __cacheData[i];
							if ((c != null) && (!c.alive || !c.exists)) {
								__chosenChar = c;
								break;
							} else i++;
						}
					}

					var oldChar:Character = strumLine.characters[event.params[1]];
					var newChar:Character = __chosenChar ?? new Character(oldChar.x, oldChar.y, event.params[2], oldChar.isPlayer);
					var stagePos = stage.getCharPos(newChar, !event.params[7] ? strumLine.data.position : null, !event.params[7]);
					if (__chosenChar != null) {
						__chosenChar.revive();
						if (stagePos != null) {
							stagePos.resetCharacter(__chosenChar);
						}
					}
					stage.applyCharStuff(newChar, !event.params[7] ? strumLine.data.position : null, event.params[1], !event.params[7]);
					if(event.params[6]) newChar.shader = oldChar.shader;

					if (Flags.CHARACTER_CHANGE_FULL_CACHE) {
						if (newChar.__swappedLeftRightAnims)
							newChar.swapLeftRightAnimations();
						if (newChar.isPlayer)
							newChar.flipX = !newChar.__baseFlipped;

						newChar.isPlayer = oldChar.isPlayer;
						newChar.fixChar(true, false);
						newChar.dance();

						if (__cacheData != null) __cacheData.remove(__chosenChar);
					}

					newChar.x += event.params[4];
					newChar.y += event.params[5];

					// useful for scripts
					var scriptEvent = gameAndCharsEvent("onCharacterChange", EventManager.get(CharacterChangeEvent).recycle(
						oldChar, newChar, event, strumLine
					));

					remove(oldChar);
					if (Flags.CHARACTER_CHANGE_FULL_CACHE) {
						final char = oldChar.curCharacter;
						if (!characterChangePool.exists(char)) {
							characterChangePool.set(char, []);
						}
						characterChangePool.get(char).push(oldChar);
						oldChar.kill();
					}
					strumLine.characters[event.params[1]] = newChar;
					#if ONLINE_ENABLED
					if (online) syncOnlineCharactersAfterChange(oldChar, newChar, event.params[0], event.params[1]);
					#end
					newChar.scripts.event("onCharacterChange", scriptEvent);

					//refresh icons
					switch(event.params[0]){
						case 0:
							iconP2.setIcon(dad.getIcon());
							iconP2.y = healthBar.y - (iconP2.height / 2);
						case 1:
							iconP1.setIcon(bf.getIcon());
							iconP1.y = healthBar.y - (iconP1.height / 2);
					}
					var leftColor:Int = dad != null && dad.iconColor != null && Options.colorHealthBar ? dad.iconColor : (opponentMode ? 0xFF66FF33 : 0xFFFF0000);
					var rightColor:Int = boyfriend != null && boyfriend.iconColor != null && Options.colorHealthBar ? boyfriend.iconColor : (opponentMode ? 0xFFFF0000 : 0xFF66FF33); // switch the colors
					healthBar.createFilledBar(leftColor, rightColor);
					healthBar.updateBar();
				}
			case "Scroll Speed Change":
				var tween = eventsTween.get("scrollSpeed");
				if (tween != null) tween.cancel();

				var finalScroll:Float = event.params[1];
				if (event.params[5] == true) finalScroll *= scrollSpeed;

				if (event.params[0] == false) scrollSpeed = finalScroll;
				else eventsTween.set("scrollSpeed", FlxTween.tween(this, {scrollSpeed: finalScroll}, (Conductor.stepCrochet / 1000) * event.params[2], {ease: CoolUtil.flxeaseFromString(event.params[3], event.params[4])}));
			case "Alt Animation Toggle":
				var strLine = strumLines.members[event.params[2]];
				if (strLine != null) {
					strLine.altAnim = cast event.params[0];

					if (strLine.characters != null) // Alt anim Idle
						for (character in strLine.characters) {
							if (character == null) continue;
							character.idleSuffix = event.params[1] ? strLine.defaultAnimSuffix : "";
						}
				}
			case "Play Animation":
				if (strumLines.members[event.params[0]] != null && strumLines.members[event.params[0]].characters != null)
					for (char in strumLines.members[event.params[0]].characters)
						if (char != null && char.hasAnim(event.params[1])) char.playAnim(event.params[1], event.params[2], event.params[3] == "NONE" ? null : event.params[3]);
			case "Unknown": // nothing
		}

		gameAndCharsEvent("onPostEvent", e);
	}

	@:dox(hide)
	public var __updateNote_event:NoteUpdateEvent = null;

	/**
	 * Forces a game over.
	 * @param character Character which died. Default to `boyfriend`.
	 * @param deathCharID Character ID (name) for game over. Default to whatever is specified in the character's XML.
	 * @param gameOverSong Song for the game over screen. Default to `this.gameOverSong` (`gameOver`)
	 * @param lossSFX SFX at the beginning of the game over (Mic drop). Default to `this.lossSFX` (`gameOverSFX`)
	 * @param retrySFX SFX played whenever the player retries. Defaults to `retrySFX` (`gameOverEnd`)
	 */
	public function gameOver(?character:Character, ?deathCharID:String, ?gameOverSong:String, ?lossSFX:String, ?retrySFX:String) {
		var charToUse:Character = character.getDefault(opponentMode ? dad : boyfriend);  // Imma still make it check null later just in case dad or bf are also null for some weird scripts  - Nex
		var event:GameOverEvent = gameAndCharsEvent("onGameOver", EventManager.get(GameOverEvent).recycle(
			charToUse == null ? 0 : charToUse.x,
			charToUse == null ? 0 : charToUse.y,
			charToUse,
			deathCharID.getDefault(charToUse != null ? charToUse.gameOverCharacter : Flags.DEFAULT_GAMEOVER_CHARACTER),
			charToUse != null ? charToUse.isPlayer : true,
			gameOverSong.getDefault(this.gameOverSong),
			lossSFX.getDefault(this.lossSFX),
			retrySFX.getDefault(this.retrySFX)
		));

		if (event.cancelled) return;

		if (character != null)
			character.stunned = true;

		persistentUpdate = false;
		persistentDraw = false;
		paused = true;

		vocals.stop();
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		for (strumLine in strumLines.members) strumLine.vocals.stop();

		deathCounter++;

		openSubState(new GameOverSubstate(event.x, event.y, event.deathCharID, event.isPlayer, event.gameOverSong, event.lossSFX, event.retrySFX));

		gameAndCharsEvent("onPostGameOver", event);
	}

	/**
	 * Ends the song.
	 */
	public function endSong():Void
	{
		#if ONLINE_ENABLED
		if (online && !onlineCanEndSong) {
			if (!onlineEndedSent) {
				onlineEndedSent = true;
				if (inst != null) inst.onComplete = null;
				funkin.online.OnlineClient.send("updateSongFP", Math.round(accuracy < 0 ? 0 : accuracy * Math.max(1, accuracyPressedNotes) * 10));
				funkin.online.OnlineClient.send("updateMaxCombo", onlineMaxCombo);
				funkin.online.OnlineClient.send("playerEnded");
			}
			return;
		}
		#end
		if (gameAndCharsEvent("onSongEnd", new CancellableEvent()).cancelled) return;
		endingSong = true;
		canPause = false;

		for (strumLine in strumLines.members) strumLine.vocals.stop();
		inst.stop();
		vocals.stop();

		if (validScore) {
			#if !switch
			FunkinSave.setSongHighscore(SONG.meta.name, difficulty, variation, {
				score: songScore,
				misses: misses,
				accuracy: accuracy,
				hits: hits,
				date: Date.now().toString()
			}, getSongChanges());
			#end
		}

		startCutscene("end-", endCutscene, nextSong, false, false);
	}

	private static inline function getSongChanges():Array<HighscoreChange> {
		var a = [];
		if (opponentMode)
			a.push(COpponentMode);
		if (coopMode)
			a.push(CCoopMode);
		return a;
	}

	/**
	 * Immediately switches to the next song, or goes back to the Story/Freeplay menu.
	 */
	public function nextSong() {
		if (isStoryMode) {
			campaignScore += songScore;
			campaignMisses += misses;
			campaignAccuracyTotal += accuracy;
			campaignAccuracyCount++;
			for (k => v in hits) campaignHits[k] += v;
			storyPlaylist.shift();
			storyVariations.shift();

			if (storyPlaylist.length <= 0) {
				FlxG.switchState(new StoryMenuState());

				if (validScore) {
					#if !switch
					// TODO: more week info saving
					FunkinSave.setWeekHighscore(storyWeek.id, difficulty, {
						score: campaignScore,
						misses: campaignMisses,
						accuracy: campaignAccuracy,
						hits: campaignHits,
						date: Date.now().toString()
					});
					#end
				}
				FlxG.save.flush();
			}
			else {
				Logs.infos('Loading next song (${storyPlaylist[0].toLowerCase()}/$difficulty/${storyVariations[0]})', "PlayState");

				registerSmoothTransition();

				__loadSong(storyPlaylist[0], difficulty, storyVariations[0]);
				FlxG.switchState(new PlayState());
			}
		}
		else if (chartingMode)
			FlxG.switchState(new funkin.editors.charter.Charter(SONG.meta.name, difficulty, variation, false));
		#if ONLINE_ENABLED
		else if (online)
			FlxG.switchState(new funkin.menus.OnlineResultsState());
		#end
		else
			FlxG.switchState(new FreeplayState());
	}

	public function registerSmoothTransition() {
		smoothTransitionData = {
			stage: curStage,
			camX: FlxG.camera.scroll.x,
			camY: FlxG.camera.scroll.y,
			camFollowX: camFollow.x,
			camFollowY: camFollow.y,
			camZoom: FlxG.camera.zoom,
			skipTransIn: true
		};
		MusicBeatState.skipTransOut = true;

		gameAndCharsCall("onRegisterSmoothTransition");
	}

	private inline function keyShit():Void
	{
		for(id=>p in strumLines.members)
			p.updateInput(id);
	}

	/**
	 * Misses a note
	 * @param strumLine The strumline the miss happened on.
	 * @param note Note to miss.
	 * @param direction Specify a custom direction in case note is null.
	 * @param player Specify a custom player in case note is null.
	 */
	public function noteMiss(strumLine:StrumLine, note:Note, ?direction:Int, ?player:Int):Void
	{
		var hasNote:Bool = note != null;
		var playerID:Null<Int> = hasNote ? strumLines.members.indexOf(strumLine) : player;
		var directionID:Null<Int> = hasNote ? note.strumID : direction;
		if (playerID == null || directionID == null || playerID == -1) return;

		if (hasNote) {
			if (Flags.SUSTAINS_AS_ONE_NOTE && note.isSustainNote) {
				strumLine.deleteNote(note);
				if (note.sustainParent.wasGoodHit) {
					note.sustainParent.wasGoodHit = false;
					note.sustainParent.tooLate = true;
					note = note.sustainParent;
				}
				else
					return;
			}
		}

		var event:NoteMissEvent = gameAndCharsEvent("onPlayerMiss", EventManager.get(NoteMissEvent).recycle(note, -10, 1, muteVocalsOnMiss, hasNote ? ((note.isSustainNote && Flags.SUSTAINS_AS_ONE_NOTE) ? -0.1425 : -0.0475) : -0.04, Paths.sound(FlxG.random.getObject(Flags.DEFAULT_MISS_SOUNDS)), FlxG.random.float(0.1, 0.2), !hasNote, combo > 5, "sad", true, true, "miss", strumLines.members[playerID].characters, playerID, hasNote ? note.noteType : null, directionID, 0));
		strumLine.onMiss.dispatch(event);
		if (event.cancelled) {
			gameAndCharsEvent("onPostPlayerMiss", event);
			return;
		}

		#if ONLINE_ENABLED
		var __onlineLocalLine:Bool = online && strumLine != null && !strumLine.cpu;
		if (__onlineLocalLine) {
			if (event.score != 0) funkin.online.OnlineClient.send("addScore", event.score);
			if (event.misses > 0) funkin.online.OnlineClient.send("addMiss");
			if (hasNote) {
				var lineIdx = strumLines.members.indexOf(strumLine);
				funkin.online.OnlineClient.send("noteMiss", [note.strumTime, note.strumID, note.isSustainNote, lineIdx, note.noteData, note.noteType]);
			}
		}
		#end

		if (strumLine != null) strumLine.addHealth(event.healthGain);
		if (gf != null && event.gfSad && gf.hasAnimation(event.gfSadAnim))
			gf.playAnim(event.gfSadAnim, event.forceGfAnim, MISS);

		if (event.resetCombo) combo = 0;

		songScore += event.score;
		misses += event.misses;

		if (event.playMissSound) FlxG.sound.play(event.missSound, event.missVolume);

		if (event.muteVocals) {
			vocals.volume = 0;
			strumLine.vocals.volume = 0;
		}

		if (event.accuracy != null) {
			accuracyPressedNotes++;
			totalAccuracyAmount += event.accuracy;

			updateRating();
		}

		if (!event.animCancelled) {
			for(char in event.characters) {
				if (char == null) continue;

				if(event.stunned) char.stunned = true;
				char.playSingAnim(event.direction, event.animSuffix, MISS, event.forceAnim);
				#if ONLINE_ENABLED
				if (__onlineLocalLine && strumLine != null) sendOnlineCharPlay(char, strumLine, event.direction, event.animSuffix, false);
				#end
			}
		}

		if (event.deleteNote && strumLine != null && hasNote)
			strumLine.deleteNote(note);

		gameAndCharsEvent("onPostPlayerMiss", event);
	}

	@:dox(hide)
	public function getNoteType(id:Int):String {
		return SONG.noteTypes[id-1];
	}

	/**
	 * Hits a note
	 * @param note Note to hit.
	 */
	public function goodNoteHit(strumLine:StrumLine, note:Note):Void
	{
		if(note == null || note.wasGoodHit) return;

		note.wasGoodHit = true;

		var noteDiff = Math.abs(Conductor.songPosition - note.strumTime), rating:Rating;
		if (!Flags.USE_LEGACY_TIMING) rating = ratingManager.judgeNote(noteDiff);
		else {
			(rating = _legacyRating).splash = false;
			if (noteDiff > hitWindow * 0.9) {
				rating.window = hitWindow;
				rating.name = "shit";
				rating.score = 50;
				rating.accuracy = 0.25;
			}
			else if (noteDiff > hitWindow * 0.75) {
				rating.window = hitWindow * 0.9;
				rating.name = "bad";
				rating.score = 100;
				rating.accuracy = 0.45;
			}
			else if (noteDiff > hitWindow * 0.2) {
				rating.window = hitWindow * 0.75;
				rating.name = "good";
				rating.score = 200;
				rating.accuracy = 0.75;
			}
			else {
				rating.window = hitWindow * 0.2;
				rating.name = "sick";
				rating.score = 300;
				rating.accuracy = 1;
				rating.splash = true;
			}
		}

		var __onlineLocalLine:Bool = false;
		#if ONLINE_ENABLED
		__onlineLocalLine = online && strumLine != null && !strumLine.cpu;
		#end
		var event:NoteHitEvent;
		if (strumLine != null && !strumLine.cpu)
			event = EventManager.get(NoteHitEvent).recycle(rating.breaksCombo, !note.isSustainNote, !note.isSustainNote, null, null, null, note, strumLine.characters, true, note.noteType, note.animSuffix.getDefault(note.strumID < strumLine.members.length ? strumLine.members[note.strumID].animSuffix : strumLine.animSuffix), "game/score/", "", note.strumID, rating.score, note.isSustainNote ? null : rating.accuracy, rating.health, rating.name, Options.splashesEnabled && !note.isSustainNote && rating.splash, null, null, null, null, null, iconP1, true);
		else
			event = EventManager.get(NoteHitEvent).recycle(false, false, false, null, null, null, note, strumLine.characters, false, note.noteType, note.animSuffix.getDefault(note.strumID < strumLine.members.length ? strumLine.members[note.strumID].animSuffix : strumLine.animSuffix), "game/score/", "", note.strumID, 0, null, 0, rating.name, false, null, null, null, null, true, iconP2, false);
		event.deleteNote = !note.isSustainNote; // work around, to allow sustain notes to be deleted
		event = scripts.event(strumLine != null && !strumLine.cpu ? "onPlayerHit" : "onDadHit", event);
		strumLine.onHit.dispatch(event);
		gameAndCharsEvent("onNoteHit", event);

		note.noSustainClip = !event.clipSustain;

		if (!event.cancelled) {
			#if ONLINE_ENABLED
			if (__onlineLocalLine) {
				if (!note.isSustainNote && event.player) {
					if (event.countScore && event.score != 0) funkin.online.OnlineClient.send("addScore", event.score);
					funkin.online.OnlineClient.send("addHitJudge", event.rating);
				}
			}
			#end

			if (!note.isSustainNote) {
				if (event.countScore) songScore += event.score;
				if (event.accuracy != null) {
					accuracyPressedNotes++;
					totalAccuracyAmount += event.accuracy;
					updateRating();
				}
				if (event.misses) {
					combo = 0;
					misses++;
				} else if (event.countAsCombo)
					combo++;

				if (event.charsComboAnim && event.player && combo > 0) {
					var comboAnim:String = 'combo$combo';

					for (sl in strumLines.members) for (c in sl.characters) {
						if (c.hasAnim(comboAnim)) c.playAnim(comboAnim, true);
					}
				}

				if (event.showRating || (event.showRating == null && event.player))
				{
					displayCombo(event);
					displayRatingNumbers(event);
					displayRating(event.rating, event);
					ratingNum += 1;
				}
				if (event.player) hits[rating.name] += 1;
			}

			if (strumLine != null) strumLine.addHealth(event.healthGain);

			if (!event.animCancelled)
				for(char in event.characters)
					if (char != null) {
						char.playSingAnim(event.direction, event.animSuffix, SING, event.forceAnim);
						#if ONLINE_ENABLED
						if (__onlineLocalLine && strumLine != null) sendOnlineCharPlay(char, strumLine, event.direction, event.animSuffix, false);
						#end
					}

			if (event.note.__strum != null) {
				if (!event.strumGlowCancelled) event.note.__strum.press(event.note.strumTime);
				if (event.showSplash) splashHandler.showSplash(event.note.splash, event.note.__strum);
			}
		}

		if (event.unmuteVocals) {
			vocals.volume = 1;
			strumLine.vocals.volume = 1;
		}
		if (event.enableCamZooming) camZooming = true;
		if (event.autoHitLastSustain) {
			if (note.nextSustain != null && note.nextSustain.nextSustain == null) {
				// its a tail!!
				note.wasGoodHit = true;
			}
		}

		if (event.deleteNote) strumLine.deleteNote(note);
		else note.updateSustainClip();

		#if ONLINE_ENABLED
		if (__onlineLocalLine && strumLine != null) {
			var lineIdx = strumLines.members.indexOf(strumLine);
			funkin.online.OnlineClient.send("noteHit", [
				note.strumTime, note.strumID, note.isSustainNote, event.rating, note.noteType,
				strumLine.notes.members.indexOf(note), true, lineIdx, note.noteData, note.noteType
			]);
			if (!event.strumGlowCancelled)
				funkin.online.OnlineClient.send("strumPlay", ["confirm", note.strumID, 0, lineIdx, note.noteData]);
			if (combo > onlineMaxCombo) onlineMaxCombo = combo;
			if (combo > onlineLastComboSent) {
				onlineLastComboSent = combo;
				funkin.online.OnlineClient.send("updateMaxCombo", onlineMaxCombo);
			}
		}
		#end

		gameAndCharsEvent("onPostNoteHit", event);
	}

	public function displayRating(myRating:String, ?evt:NoteHitEvent):Void 
	{
		var event:RatingsShowEvent = EventManager.get(RatingsShowEvent).recycle(comboGroup.recycleLoop(FlxSprite), null, null, null, null, 0.7, true, "game/score/", "", 550, FlxPoint.get(FlxG.random.int(0, 10), FlxG.random.int(140, 175)), 0.2, (Conductor.crochet * 0.001), true, false, false, true, null, FlxPoint.get(comboGroup.x + -40, comboGroup.y + -60), true, myRating, null);
		gameAndCharsEvent("onRatingsShown", event);

		if (event.cancelled || !event.displayRating) { // TODO: Find a better way for this?
			event.ratingSprite.kill();
			return;
		}

		var hasEvent:Bool = evt != null;

		var pre:String = hasEvent && (event.ratingPrefix == null || event.ratingPrefix == "game/score/") ? evt.ratingPrefix : event.ratingPrefix;
		var suf:String = hasEvent && (event.ratingSuffix == null || event.ratingSuffix == "") ? evt.ratingSuffix : event.ratingSuffix;

		var ratingScale:Float = hasEvent && evt.ratingScale != null ? evt.ratingScale : event.ratingScale;

		var rating:FlxSprite = event.ratingSprite.loadAnimatedGraphic(Paths.image('${pre}${event.rating}${suf}'));
		if (event.resetSprite) {
			CoolUtil.resetSprite(rating, event.position.x, event.position.y);
		}
		rating.acceleration.y = event.acceleration;
		rating.velocity.y -= event.velocity.y;
		rating.velocity.x -= event.velocity.x;
		rating.scale.set(ratingScale, ratingScale);
		rating.antialiasing = hasEvent && evt.ratingAntialiasing != null ? evt.ratingAntialiasing : event.ratingAntialiasing;
		rating.updateHitbox();

		if (event.playTween) {
			event.tween = FlxTween.tween(rating, {alpha: 0}, event.tweenDuration, {
				startDelay: event.startDelay,
				onComplete: function(tween:FlxTween) {
					rating.kill();
				}
			});
		}
		gameAndCharsEvent("onPostRatingsShown", event);

		event.velocity.put();
		event.position.put();
	}

	public function displayCombo(?evt:NoteHitEvent):Void {
		if (minDigitDisplay >= 0 && (combo == 0 || combo >= minDigitDisplay)) {
			var event:RatingsShowEvent = EventManager.get(RatingsShowEvent).recycle(null, null, comboGroup.recycleLoop(FlxSprite), null, null, 0.7, true, "game/score/", "", 600, FlxPoint.get(FlxG.random.int(0, 10), 150), 0.2, (Conductor.crochet * 0.001), false, false, evt != null && evt.displayCombo != null ? evt.displayCombo : defaultDisplayCombo, true, null, FlxPoint.get(comboGroup.x, comboGroup.y), true, null, null);
			gameAndCharsEvent("onRatingsShown", event);

			if (event.cancelled || !event.displayCombo) { // TODO: Find a better way for this?
				event.comboSprite.kill();
				return;
			}

			var hasEvent:Bool = evt != null;

			var pre:String = hasEvent && (event.ratingPrefix == null || event.ratingPrefix == "game/score/") ? evt.ratingPrefix : event.ratingPrefix;
			var suf:String = hasEvent && (event.ratingSuffix == null || event.ratingSuffix == "") ? evt.ratingSuffix : event.ratingSuffix;

			var ratingScale:Float = hasEvent && evt.ratingScale != null ? evt.ratingScale : event.ratingScale;

			var comboSpr:FlxSprite = event.comboSprite.loadAnimatedGraphic(Paths.image('${pre}combo${suf}'));
			if (event.resetSprite) {
				CoolUtil.resetSprite(comboSpr, event.position.x, event.position.y);
			}
			comboSpr.acceleration.y = event.acceleration;
			comboSpr.velocity.y -= event.velocity.y;
			comboSpr.velocity.x += event.velocity.x;
			comboSpr.scale.set(ratingScale, ratingScale);
			comboSpr.antialiasing = hasEvent && evt.ratingAntialiasing != null ? evt.ratingAntialiasing : event.ratingAntialiasing;
			comboSpr.updateHitbox();

			if (event.playTween) {
				event.tween = FlxTween.tween(comboSpr, {alpha: 0}, event.tweenDuration, {
					onComplete: function(tween:FlxTween) {
						comboSpr.kill();
					},
					startDelay: event.startDelay
				});
			}
			gameAndCharsEvent("onPostRatingsShown", event);

			event.velocity.put();
			event.position.put();
		}
	}

	public function displayRatingNumbers(?evt:NoteHitEvent):Void {
		if (minDigitDisplay >= 0 && (combo == 0 || combo >= minDigitDisplay)) {
			var separatedScore:String = Std.string(combo).addZeros(3);
			for (i in 0...separatedScore.length)
			{
				var event:RatingsShowEvent = EventManager.get(RatingsShowEvent).recycle(null, comboGroup.recycleLoop(FlxSprite), null, 0.5, true, null, null, "game/score/", "", FlxG.random.int(200, 300), FlxPoint.get(FlxG.random.float(-5, 5), FlxG.random.int(140, 160)), 0.2, (Conductor.crochet * 0.002), false, true, false, true, 43, FlxPoint.get(comboGroup.x - 90, comboGroup.y + 80), true, null, null);
				gameAndCharsEvent("onRatingsShown", event);

				if (event.cancelled || !event.displayNumbers) { // TODO: Find a better way for this?
					event.numberSprite.kill();
					continue;
				}

				var hasEvent:Bool = evt != null;

				var pre:String = hasEvent && (event.ratingPrefix == null || event.ratingPrefix == "game/score/") ? evt.ratingPrefix : event.ratingPrefix;
				var suf:String = hasEvent && (event.ratingSuffix == null || event.ratingSuffix == "") ? evt.ratingSuffix : event.ratingSuffix;

				var numScale:Float = hasEvent && evt.numScale != null ? evt.numScale : event.numScale;

				var numScore:FlxSprite = event.numberSprite.loadAnimatedGraphic(Paths.image('${pre}num${separatedScore.charAt(i)}${suf}'));
				event.position.x += event.numSpacing * i;
				if (event.resetSprite) {
					CoolUtil.resetSprite(numScore, event.position.x, event.position.y);
				}
				numScore.antialiasing = hasEvent && evt.numAntialiasing != null ? evt.numAntialiasing : event.numAntialiasing;
				numScore.scale.set(numScale, numScale);
				numScore.updateHitbox();

				numScore.acceleration.y = event.acceleration;
				numScore.velocity.y -= event.velocity.y;
				numScore.velocity.x = event.velocity.x;

				if (event.playTween) {
					event.tween = FlxTween.tween(numScore, {alpha: 0}, event.tweenDuration, {
						onComplete: function(tween:FlxTween) {
							numScore.kill();
						},
						startDelay: event.startDelay
					});
				}
				gameAndCharsEvent("onPostRatingsShown", event);

				event.velocity.put();
				event.position.put();
			}
		}
	}

	public inline function deleteNote(note:Note)
		if (note.strumLine != null)
			note.strumLine.deleteNote(note);

	@:dox(hide)
	override function stepHit(curStep:Int)
	{
		super.stepHit(curStep);
		scripts.callOne("stepHit", curStep);
	}

	@:dox(hide)
	override function measureHit(curMeasure:Int)
	{
		super.measureHit(curMeasure);
		scripts.callOne("measureHit", curMeasure);
	}

	@:dox(hide)
	override function beatHit(curBeat:Int)
	{
		super.beatHit(curBeat);

		if (doIconBop)
			for (icon in iconArray)
				if (icon.bump != null)
					icon.bump();

		scripts.callOne("beatHit", curBeat);
	}

	public function addScript(file:String) {
		var ext = Path.extension(file).toLowerCase();
		if (Script.scriptExtensions.contains(ext)) {
			var script = Script.create(file);
			if (!Flags.DISPATCH_DUMMY_SCRIPT && script is DummyScript) return;
			scripts.add(script);
		}
	}

	#if ONLINE_ENABLED
	// ONLINE HELPERS
	public function getOnlineStrumLinesForSide(isBfSide:Bool):Array<StrumLine> {
		var arr:Array<StrumLine> = [];
		if (strumLines == null) return arr;
		for (strumLine in strumLines.members) {
			if (strumLine == null || strumLine.data == null) continue;
			var type:Int = strumLine.data.type;
			if (type == 2) continue; // additional/custom lines are not tied to BF/Dad side
			if ((type == 1) == isBfSide) arr.push(strumLine);
		}
		return arr;
	}
	public function getLocalStrumLines():Array<StrumLine> {
		var arr:Array<StrumLine> = [];
		if (strumLines == null) return arr;
		for (strumLine in strumLines.members) if (strumLine != null && !strumLine.cpu) arr.push(strumLine);
		return arr;
	}
	public function getOnlineStrumLinesForPlayer(sid:String):Array<StrumLine> {
		var player = funkin.online.Online.getPlayer(sid);
		return getOnlineStrumLinesForSide(player == null ? funkin.online.Online.playsAsBF() : player.bfSide);
	}
	public function getOnlineCharactersForSide(isBfSide:Bool):Array<Character> {
		var chars:Array<Character> = [];
		for (strumLine in getOnlineStrumLinesForSide(isBfSide))
			for (char in strumLine.characters) if (char != null && !chars.contains(char)) chars.push(char);
		return chars;
	}
	public function getOnlineCharactersForPlayer(sid:String):Array<Character> {
		if (onlinePlayerChars.exists(sid)) return onlinePlayerChars.get(sid).copy();
		var player = funkin.online.Online.getPlayer(sid);
		return getOnlineCharactersForSide(player == null ? funkin.online.Online.playsAsBF() : player.bfSide);
	}
	public function getOnlineLocalActingCharacters():Array<Character> {
		var sid = funkin.online.Online.getSelfSID();
		if (online && sid != null && onlinePlayerChars.exists(sid)) return onlinePlayerChars.get(sid).copy();
		var arr:Array<Character> = [];
		if (strumLines != null) for (sl in strumLines.members) {
			if (sl == null || sl.cpu || sl.characters == null) continue;
			for (c in sl.characters) if (c != null && !arr.contains(c)) arr.push(c);
		}
		return arr;
	}
	public function getOnlineCharacterForPlayer(sid:String, lineIdx:Int = -1, charIdx:Int = -1):Character {
		if (sid != null && lineIdx >= 0 && charIdx >= 0) {
			var key:String = sid + "|" + lineIdx + "|" + charIdx;
			if (onlineCloneByKey.exists(key)) return onlineCloneByKey.get(key);
		}
		if (sid != null && onlinePlayerChars.exists(sid) && onlinePlayerChars.get(sid).length > 0)
			return onlinePlayerChars.get(sid)[0];
		return null;
	}
	public function getOnlineStrumLineByIndex(index:Int):StrumLine {
		if (strumLines == null || index < 0 || index >= strumLines.members.length) return null;
		return strumLines.members[index];
	}
	public function sendOnlineCharPlay(char:Character, strumLine:StrumLine, direction:Int, animSuffix:String, isGf:Bool = false, special:Bool = false) {
		if (!online || char == null || strumLine == null) return;
		var lineIdx = strumLines.members.indexOf(strumLine);
		var charIdx = strumLine.characters == null ? -1 : strumLine.characters.indexOf(char);
		funkin.online.OnlineClient.send("charPlay", [isGf ? "sad" : char.getSingAnim(direction, animSuffix), isGf, special, lineIdx, charIdx]);
	}
	private function updateOnlineHideGF() {
		if (!online || strumLines == null || !funkin.online.Online.isConnected()) return;
		var state = funkin.online.Online.getRoomState();
		if (state == null) return;
		var hide:Bool = state.hideGF == true;
		if (hide == onlineHideGF && !hide) return;
		onlineHideGF = hide;
		for (line in strumLines.members) {
			if (line == null || line.data == null || line.data.type != 2) continue;
			if (line.characters != null) for (c in line.characters) if (c != null) c.visible = !hide;
		}
	}
	private function setupOnlineStrumLines() {
		var hasRemoteBF = false, hasRemoteDad = false;
		for (p in funkin.online.Online.getPlayers()) {
			if (p.sid == onlineSID) continue;
			if (p.player.bfSide) hasRemoteBF = true; else hasRemoteDad = true;
		}
		// Any side controlled by another player is driven by that player's messages.
		for (strumLine in strumLines.members) {
			if (strumLine == null || strumLine.data == null) continue;
			strumLine.onlineRemote = false;
			if (strumLine.data.type == 2) {
				strumLine.cpu = true;
				continue;
			}
			var isBfSide = strumLine.data.type == 1;
			var localPlaysSide = isBfSide == funkin.online.Online.playsAsBF();
			// Only the local player's side accepts local input; the other side is remote/CPU.
			strumLine.cpu = !localPlaysSide;
			if (!localPlaysSide && (isBfSide ? hasRemoteBF : hasRemoteDad)) strumLine.onlineRemote = true;
		}
		setupOnlineCharacters();
	}
	private function setupOnlineCharacters() {
		if (!online || strumLines == null) return;
		onlinePlayerChars.clear();
		onlineCloneByKey.clear();
		onlineCharacterSyncEntries = [];
		onlineSourceOffsets.clear();
		onlineCharacterSlotRefs = [];
		var players = funkin.online.Online.getPlayers();
		if (players.length == 0) return;
		var selfSID = funkin.online.Online.getSelfSID();
		var localSide = funkin.online.Online.playsAsBF();

		for (isBfSide in [false, true]) {
			var sidePlayers = [];
			for (entry in players) if (entry.player.bfSide == isBfSide) sidePlayers.push(entry);
			if (sidePlayers.length == 0) continue;
			var sideLines = getOnlineStrumLinesForSide(isBfSide);
			if (sideLines.length == 0) continue;

			var baseOwner:{sid:String, player:funkin.online.schema.Player} = null;
			if (localSide == isBfSide) for (entry in sidePlayers) if (entry.sid == selfSID) baseOwner = entry;
			if (baseOwner == null) for (entry in sidePlayers) {
				if (baseOwner == null) baseOwner = entry;
				else {
					var oz:Float = cast entry.player.ox;
					var bz:Float = cast baseOwner.player.ox;
					if (oz < bz) baseOwner = entry;
				}
			}
			if (baseOwner == null) continue;
			var baseOx:Float = baseOwner.player.ox == null ? 0 : cast baseOwner.player.ox;
			var step:Float = isBfSide ? 250 : -250;

			var refs:Array<{lineIdx:Int, charIdx:Int, char:Character, x:Float, y:Float}> = [];
			for (lineIdx in 0...strumLines.members.length) {
				var line = strumLines.members[lineIdx];
				if (line == null || line.data == null || line.data.type == 2 || line.characters == null) continue;
				if ((line.data.type == 1) != isBfSide) continue;
				for (charIdx in 0...line.characters.length) {
					var c = line.characters[charIdx];
					if (c == null) continue;
					refs.push({lineIdx: lineIdx, charIdx: charIdx, char: c, x: c.x, y: c.y});
				}
			}
			if (refs.length == 0) continue;

			for (r in refs) {
				r.char.x += baseOx * step;
				onlineSourceOffsets.set(r.char, baseOx * step);
				onlineCharacterSlotRefs.push({char: r.char, lineIdx: r.lineIdx, charIdx: r.charIdx});
			}

			registerOnlinePlayerCharacters(baseOwner.sid, refs, null);
			for (entry in sidePlayers) {
				if (entry.sid == baseOwner.sid) continue;
				var ox:Float = entry.player.ox == null ? 0 : cast entry.player.ox;
				var clones:Array<Character> = [];
				for (r in refs) {
					var clone = new Character(r.x + ox * step, r.y, r.char.curCharacter, r.char.isPlayer);
					clone.scale.set(r.char.scale.x, r.char.scale.y);
					clone.flipX = r.char.flipX;
					clone.angle = r.char.angle;
					clone.skew.copyFrom(r.char.skew);
					clone.zoomFactor = r.char.zoomFactor;
					clone.scrollFactor.copyFrom(r.char.scrollFactor);
					clone.alpha = r.char.alpha;
					clone.antialiasing = r.char.antialiasing;
					clone.cameraOffset.copyFrom(r.char.cameraOffset);
					clone.globalOffset.copyFrom(r.char.globalOffset);
					clone.playerOffsets = r.char.playerOffsets;
					clone.danceOnBeat = r.char.danceOnBeat;
					clone.centeredCamera = r.char.centeredCamera;
					if (r.char.cameras != null) clone.cameras = r.char.cameras.copy();
					var baseIndex = members.indexOf(r.char);
					if (baseIndex >= 0) insert(baseIndex + 1, clone); else add(clone);
					clones.push(clone);
					onlineCharacterSyncEntries.push({
						clone: clone,
						source: r.char,
						sid: entry.sid,
						ownerSid: baseOwner.sid,
						lineIdx: r.lineIdx,
						charIdx: r.charIdx,
						dx: clone.x - r.char.x,
						dy: clone.y - r.char.y,
						customAnim: null
					});
					var key:String = entry.sid + "|" + r.lineIdx + "|" + r.charIdx;
					onlineCloneByKey.set(key, clone);
				}
				onlinePlayerChars.set(entry.sid, clones);
			}

			var ownerOrder = sidePlayers.copy();
			ownerOrder.sort(function(a, b) {
				var ao:Float = a.player.ox == null ? 0 : cast a.player.ox;
				var bo:Float = b.player.ox == null ? 0 : cast b.player.ox;
				if (ao < bo) return -1;
				if (ao > bo) return 1;
				if (a.sid < b.sid) return -1;
				if (a.sid > b.sid) return 1;
				return 0;
			});
			if (ownerOrder.length > 1) {
				var canonicalOrder:Array<String> = [];
				for (i in 0...ownerOrder.length) canonicalOrder.push(ownerOrder[ownerOrder.length - 1 - i].sid);
				for (r in refs) {
					var orderedChars:Array<Character> = [];
					for (sid in canonicalOrder) {
						var c = onlineCloneByKey.get(sid + "|" + r.lineIdx + "|" + r.charIdx);
						if (c != null) orderedChars.push(c);
					}
					if (orderedChars.length <= 1) continue;
					var targetIndex:Int = members.length;
					for (c in orderedChars) {
						var idx = members.indexOf(c);
						if (idx >= 0 && idx < targetIndex) targetIndex = idx;
					}
					for (c in orderedChars) remove(c, true);
					for (i in 0...orderedChars.length) insert(targetIndex + i, orderedChars[i]);
				}
			}
		}
	}
	public function setOnlineCharacterSync(sid:String, enabled:Bool):Void {
		if (sid == null) return;
		onlineCharacterSyncSettings.set(sid, enabled);
		if (enabled) updateOnlineCharacterSync();
	}
	public function isOnlineCharacterSyncEnabled(sid:String):Bool {
		if (sid == null) return true;
		return !onlineCharacterSyncSettings.exists(sid) || onlineCharacterSyncSettings.get(sid);
	}
	public function setOnlineCharacterSyncForSide(isBfSide:Bool, enabled:Bool):Void {
		if (!online || !funkin.online.Online.isConnected()) return;
		for (p in funkin.online.Online.getPlayers())
			if (p.player.bfSide == isBfSide) setOnlineCharacterSync(p.sid, enabled);
	}
	public function setOnlineCharacterSyncAll(enabled:Bool):Void {
		if (!online || !funkin.online.Online.isConnected()) return;
		for (p in funkin.online.Online.getPlayers()) setOnlineCharacterSync(p.sid, enabled);
	}
	public function setOnlineCharacterAnimSync(animName:String, enabled:Bool):Void {
		if (animName == null || animName == "") return;
		if (enabled) onlineCharacterAnimSyncDisabled.remove(animName);
		else onlineCharacterAnimSyncDisabled.set(animName, true);
		if (online && funkin.online.Online.isConnected()) updateOnlineCharacterSync();
	}
	public function isOnlineCharacterAnimSyncEnabled(animName:String):Bool {
		if (animName == null || animName == "") return true;
		return !onlineCharacterAnimSyncDisabled.exists(animName);
	}
	private function copyOnlineCloneProperties(source:Character, clone:Character):Void {
		clone.scale.copyFrom(source.scale);
		clone.flipX = source.flipX;
		clone.flipY = source.flipY;
		clone.angle = source.angle;
		clone.skew.copyFrom(source.skew);
		clone.zoomFactor = source.zoomFactor;
		clone.angleFactor = source.angleFactor;
		clone.scrollFactor.copyFrom(source.scrollFactor);
		clone.alpha = source.alpha;
		clone.antialiasing = source.antialiasing;
		clone.cameraOffset.copyFrom(source.cameraOffset);
		clone.globalOffset.copyFrom(source.globalOffset);
		clone.extraOffset.copyFrom(source.extraOffset);
		clone.playerOffsets = source.playerOffsets;
		clone.danceOnBeat = source.danceOnBeat;
		clone.centeredCamera = source.centeredCamera;
		clone.cameras = source.cameras;
		clone.color = source.color;
		clone.blend = source.blend;
		clone.shader = source.shader;
		clone.shaderEnabled = source.shaderEnabled;
		clone.visible = source.visible;
		clone.origin.copyFrom(source.origin);
		clone.offset.copyFrom(source.offset);
		clone.health = source.health;
	}
	private function reorderOnlineCharacterGroup(isBfSide:Bool, lineIdx:Int, charIdx:Int):Void {
		if (!funkin.online.Online.isConnected()) return;
		var sidePlayers = [];
		for (p in funkin.online.Online.getPlayers())
			if (p.player.bfSide == isBfSide) sidePlayers.push(p);
		if (sidePlayers.length <= 1) return;
		sidePlayers.sort(function(a, b) {
			var ao:Float = a.player.ox == null ? 0 : cast a.player.ox;
			var bo:Float = b.player.ox == null ? 0 : cast b.player.ox;
			if (ao < bo) return -1;
			if (ao > bo) return 1;
			if (a.sid < b.sid) return -1;
			if (a.sid > b.sid) return 1;
			return 0;
		});
		var orderedChars:Array<Character> = [];
		for (i in 0...sidePlayers.length) {
			var sid:String = sidePlayers[sidePlayers.length - 1 - i].sid;
			var c = onlineCloneByKey.get(sid + "|" + lineIdx + "|" + charIdx);
			if (c != null) orderedChars.push(c);
		}
		if (orderedChars.length <= 1) return;
		var targetIndex:Int = members.length;
		for (c in orderedChars) {
			var idx = members.indexOf(c);
			if (idx >= 0 && idx < targetIndex) targetIndex = idx;
		}
		for (c in orderedChars) remove(c, true);
		for (i in 0...orderedChars.length) insert(targetIndex + i, orderedChars[i]);
	}
	private function syncOnlineCharactersAfterChange(oldChar:Character, newChar:Character, lineIdx:Dynamic, charIdx:Dynamic):Void {
		if (oldChar == null || newChar == null) return;
		var sourceOffset:Float = onlineSourceOffsets.exists(oldChar) ? onlineSourceOffsets.get(oldChar) : 0;
		if (Math.abs(newChar.x - oldChar.x) > 1) newChar.x += sourceOffset;
		onlineSourceOffsets.remove(oldChar);
		onlineSourceOffsets.set(newChar, sourceOffset);

		for (slot in onlineCharacterSlotRefs)
			if (slot.char == oldChar) slot.char = newChar;
		for (arr in onlinePlayerChars)
			for (i in 0...arr.length) if (arr[i] == oldChar) arr[i] = newChar;
		for (key in onlineCloneByKey.keys())
			if (onlineCloneByKey.get(key) == oldChar) onlineCloneByKey.set(key, newChar);

		var lidx:Int = Std.int(lineIdx);
		var cidx:Int = Std.int(charIdx);
		for (entry in onlineCharacterSyncEntries) {
			if (entry.source != oldChar) continue;
			entry.source = newChar;
			var oldClone:Character = entry.clone;
			if (oldClone == null) continue;
			var newClone:Character = new Character(newChar.x + entry.dx, newChar.y + entry.dy, newChar.curCharacter, newChar.isPlayer);
			copyOnlineCloneProperties(newChar, newClone);
			newClone.x = newChar.x + entry.dx;
			newClone.y = newChar.y + entry.dy;
			var idx:Int = members.indexOf(oldClone);
			remove(oldClone, true);
			oldClone.kill();
			if (idx >= 0) insert(idx, newClone); else add(newClone);
			var arr = onlinePlayerChars.get(entry.sid);
			if (arr != null)
				for (i in 0...arr.length) if (arr[i] == oldClone) arr[i] = newClone;
			onlineCloneByKey.set(entry.sid + "|" + lidx + "|" + cidx, newClone);
			entry.clone = newClone;
			entry.customAnim = null;
		}
		var line = (lidx >= 0 && lidx < strumLines.members.length) ? strumLines.members[lidx] : null;
		var isBfSide:Bool = line != null && line.data != null && line.data.type == 1;
		reorderOnlineCharacterGroup(isBfSide, lidx, cidx);
	}
	private function updateOnlineCharacterSources() {
		if (!online) return;
		var guard:Int = 0;
		while (guard++ < 8) {
			var changed:Bool = false;
			for (slot in onlineCharacterSlotRefs) {
				var line = (slot.lineIdx >= 0 && slot.lineIdx < strumLines.members.length) ? strumLines.members[slot.lineIdx] : null;
				if (line == null || line.characters == null || slot.charIdx >= line.characters.length) continue;
				var current:Character = line.characters[slot.charIdx];
				if (current != null && current != slot.char) {
					syncOnlineCharactersAfterChange(slot.char, current, slot.lineIdx, slot.charIdx);
					changed = true;
					break;
				}
			}
			if (!changed) break;
		}
	}
	private static inline function onlinePointChanged(a:FlxPoint, b:FlxPoint):Bool {
		return a.x != b.x || a.y != b.y;
	}
	private static function onlineCamerasChanged(a:Array<FlxCamera>, b:Array<FlxCamera>):Bool {
		if (a == b) return false;
		if (a == null || b == null) return true;
		if (a.length != b.length) return true;
		for (i in 0...a.length) if (a[i] != b[i]) return true;
		return false;
	}
	private function updateOnlineCharacterSync() {
		if (!online) return;
		updateOnlineCharacterSources();
		for (entry in onlineCharacterSyncEntries) {
			var clone:Character = entry.clone;
			var source:Character = entry.source;
			if (clone == null || source == null) continue;
			if (!isOnlineCharacterSyncEnabled(entry.sid) || !isOnlineCharacterSyncEnabled(entry.ownerSid)) continue;

			var targetX:Float = source.x + entry.dx;
			var targetY:Float = source.y + entry.dy;
			if (clone.x != targetX) clone.x = targetX;
			if (clone.y != targetY) clone.y = targetY;
			if (clone.visible != source.visible) clone.visible = source.visible;
			if (onlinePointChanged(clone.scale, source.scale)) clone.scale.copyFrom(source.scale);
			if (clone.angle != source.angle) clone.angle = source.angle;
			if (clone.flipX != source.flipX) clone.flipX = source.flipX;
			if (clone.flipY != source.flipY) clone.flipY = source.flipY;
			if (onlinePointChanged(clone.origin, source.origin)) clone.origin.copyFrom(source.origin);
			if (onlinePointChanged(clone.offset, source.offset)) clone.offset.copyFrom(source.offset);
			if (onlinePointChanged(clone.skew, source.skew)) clone.skew.copyFrom(source.skew);
			if (onlinePointChanged(clone.scrollFactor, source.scrollFactor)) clone.scrollFactor.copyFrom(source.scrollFactor);
			if (onlinePointChanged(clone.cameraOffset, source.cameraOffset)) clone.cameraOffset.copyFrom(source.cameraOffset);
			if (onlinePointChanged(clone.globalOffset, source.globalOffset)) clone.globalOffset.copyFrom(source.globalOffset);
			if (onlinePointChanged(clone.extraOffset, source.extraOffset)) clone.extraOffset.copyFrom(source.extraOffset);
			if (clone.zoomFactor != source.zoomFactor) clone.zoomFactor = source.zoomFactor;
			if (clone.angleFactor != source.angleFactor) clone.angleFactor = source.angleFactor;
			if (clone.antialiasing != source.antialiasing) clone.antialiasing = source.antialiasing;
			if (clone.blend != source.blend) clone.blend = source.blend;
			if (clone.shader != source.shader) clone.shader = source.shader;
			if (clone.shaderEnabled != source.shaderEnabled) clone.shaderEnabled = source.shaderEnabled;
			if (onlineCamerasChanged(clone.cameras, source.cameras)) clone.cameras = source.cameras;
			if (clone.playerOffsets != source.playerOffsets) clone.playerOffsets = source.playerOffsets;
			if (clone.danceOnBeat != source.danceOnBeat) clone.danceOnBeat = source.danceOnBeat;
			if (clone.centeredCamera != source.centeredCamera) clone.centeredCamera = source.centeredCamera;
			if (clone.health != source.health) clone.health = source.health;

			if (!source.isMissing && !clone.isMissing) {
				if (clone.alpha != source.alpha) clone.alpha = source.alpha;
				if (clone.color != source.color) clone.color = source.color;
				var st = source.colorTransform;
				var ct = clone.colorTransform;
				if (ct.redMultiplier != st.redMultiplier) ct.redMultiplier = st.redMultiplier;
				if (ct.greenMultiplier != st.greenMultiplier) ct.greenMultiplier = st.greenMultiplier;
				if (ct.blueMultiplier != st.blueMultiplier) ct.blueMultiplier = st.blueMultiplier;
				if (ct.alphaMultiplier != st.alphaMultiplier) ct.alphaMultiplier = st.alphaMultiplier;
				if (ct.redOffset != st.redOffset) ct.redOffset = st.redOffset;
				if (ct.greenOffset != st.greenOffset) ct.greenOffset = st.greenOffset;
				if (ct.blueOffset != st.blueOffset) ct.blueOffset = st.blueOffset;
				if (ct.alphaOffset != st.alphaOffset) ct.alphaOffset = st.alphaOffset;
			}

			var sourceAnim:String = source.getAnimName();
			var isBaseAnim:Bool = isBaseGlobalCharacterAnim(sourceAnim);
			var isAnimSyncDisabled:Bool = sourceAnim != null && !isOnlineCharacterAnimSyncEnabled(sourceAnim);
			if (!isBaseAnim && !isAnimSyncDisabled) {
				if (clone.getAnimName() != sourceAnim && clone.hasAnimation(sourceAnim))
					clone.playAnim(sourceAnim, true);
				if (source.animation != null && source.animation.curAnim != null
					&& clone.animation != null && clone.animation.curAnim != null
					&& clone.getAnimName() == sourceAnim
					&& clone.animation.curAnim.curFrame != source.animation.curAnim.curFrame)
					clone.animation.curAnim.curFrame = source.animation.curAnim.curFrame;
				entry.customAnim = sourceAnim;
			} else if (!isAnimSyncDisabled && entry.customAnim != null) {
				if (clone.getAnimName() == entry.customAnim && sourceAnim != null && clone.hasAnimation(sourceAnim)) {
					clone.playAnim(sourceAnim, true);
					if (source.animation != null && source.animation.curAnim != null
						&& clone.animation != null && clone.animation.curAnim != null
						&& clone.getAnimName() == sourceAnim
						&& clone.animation.curAnim.curFrame != source.animation.curAnim.curFrame)
						clone.animation.curAnim.curFrame = source.animation.curAnim.curFrame;
				}
				entry.customAnim = null;
			}
			if (onlinePointChanged(clone.offset, source.offset)) clone.offset.copyFrom(source.offset);
		}
	}
	private static function isBaseGlobalCharacterAnim(name:String):Bool {
		if (name == null || name == "") return true;
		if (name.startsWith("sing") || name.startsWith("dance") || name.startsWith("idle") || name.startsWith("combo")) return true;
		return name == "miss" || name == "hurt"
			|| name == "hey" || name == "hey-alt"
			|| name == "taunt" || name == "taunt-alt"
			|| name == "ready" || name == "sad" || name == "scared" || name == "cheer"
			|| name == "firstDeath" || name == "deathLoop" || name == "deathConfirm"
			|| name == "gameover" || name == "gameOver" || name == "lose" || name == "win" || name == "tie";
	}
	private function registerOnlinePlayerCharacters(sid:String, refs:Array<Dynamic>, clones:Array<Character>) {
		var arr:Array<Character> = [];
		for (i in 0...refs.length) {
			var r = refs[i];
			var c:Character = clones != null ? clones[i] : r.char;
			arr.push(c);
			if (clones == null) onlineCloneByKey.set(sid + "|" + r.lineIdx + "|" + r.charIdx, c);
		}
		onlinePlayerChars.set(sid, arr);
	}
	private function findOnlineNote(strumLine:StrumLine, time:Float, noteData:Int, sustain:Bool):Note {
		if (strumLine == null) return null;
		var best:Note = null;
		for (note in strumLine.notes.members) {
			if (note == null || !note.exists) continue;
			if (note.isSustainNote != sustain) continue;
			if (note.noteData != noteData && note.strumID != noteData) continue;
			var diff = Math.abs(note.strumTime - time);
			if (diff <= 3 && (best == null || diff < Math.abs(best.strumTime - time))) best = note;
		}
		return best;
	}
	private function setupOnlineMessages() {
		funkin.online.Online.clearListeners();
		funkin.online.Online.onMessage("startSong", function(_) {
			Logs.infos('[Online] Starting countdown');
			if (inCutscene) inCutscene = false;
			onlineWaitingForStart = false;
			if (onlineReadyText != null) onlineReadyText.visible = false;
			startCountdown();
		});
		funkin.online.Online.onMessage("endSong", function(_) {
			Logs.infos('[Online] Server ended the song');
			onlineCanEndSong = true;
			funkin.online.OnlineClient.sendStatus("Results");
			if (subState != null) closeSubState();
			endSong();
		});
		funkin.online.Online.onMessage("custom", function(message:Dynamic) {
			if (message == null || !(message is Array)) return;
			gameAndCharsCall("onCustomMessage", [message]);
		});
		funkin.online.Online.onMessage("strumPlay", function(data:Dynamic) {
			if (!(data is Array) || (data:Array<Dynamic>).length < 2) return;
			var arr:Array<Dynamic> = data;
			var sid:String = arr[0];
			var msg:Array<Dynamic> = arr[1];
			if (msg == null || msg.length < 2) return;
			if (sid == onlineSID) return;
			var player = funkin.online.Online.getPlayer(sid);
			if (player == null) return;
			var lineIdx:Int = (msg.length > 3 && msg[3] != null) ? Std.int(msg[3]) : -1;
			var line:StrumLine = lineIdx >= 0 ? getOnlineStrumLineByIndex(lineIdx) : null;
			if (line == null) {
				var lines = getOnlineStrumLinesForSide(player.bfSide);
				if (lines.length == 0) return;
				line = lines[0];
			}
			if (!line.cpu) return; // local player controls this side.
			var strumIdx:Int = Std.int(msg[1]);
			var spr = line.members[strumIdx];
			if (spr != null) {
				var anim:String = Std.string(msg[0]);
				spr.playAnim(anim, true);
				if (anim == "confirm") spr.lastHit = Conductor.songPosition;
			}
			gameAndCharsCall("onOnlineStrumPlay", [sid, msg]);
		});
		funkin.online.Online.onMessage("charPlay", function(data:Dynamic) {
			if (!(data is Array) || (data:Array<Dynamic>).length < 2) return;
			var arr:Array<Dynamic> = data;
			var sid:String = arr[0];
			var msg:Array<Dynamic> = arr[1];
			if (msg == null || msg.length < 1 || msg[0] == null) return;
			var anim:String = Std.string(msg[0]);
			var isGf:Bool = msg.length > 1 && msg[1] == true;
			var special:Bool = msg.length > 2 && msg[2] == true;
			if (isGf) {
				if (gf != null) {
					gf.playAnim(anim, true);
				}
			} else {
				var lineIdx:Int = (msg.length > 3 && msg[3] != null) ? Std.int(msg[3]) : -1;
				var charIdx:Int = (msg.length > 4 && msg[4] != null) ? Std.int(msg[4]) : -1;
				var char:Character = getOnlineCharacterForPlayer(sid, lineIdx, charIdx);
				if (char == null && lineIdx >= 0 && charIdx >= 0) {
					var line = getOnlineStrumLineByIndex(lineIdx);
					if (line != null && line.characters != null && charIdx < line.characters.length)
						char = line.characters[charIdx];
				}
				if (char == null) {
					var chars = getOnlineCharactersForPlayer(sid);
					if (chars.length > 0) char = chars[0];
				}
				if (char != null) {
					char.playAnim(anim, true);
				}
			}
			gameAndCharsCall("onOnlineCharPlay", [sid, msg]);
		});
		funkin.online.Online.onMessage("noteHit", function(data:Dynamic) {
			if (!(data is Array) || (data:Array<Dynamic>).length < 2) return;
			var arr:Array<Dynamic> = data;
			var sid:String = arr[0];
			var msg:Array<Dynamic> = arr[1];
			if (msg == null || msg.length < 3 || sid == onlineSID) return;
			var player = funkin.online.Online.getPlayer(sid);
			if (player == null) return;
			var time:Float = cast msg[0];
			var sustain:Bool = msg[2] == true;
			var lineIdx:Int = (msg.length > 7 && msg[7] != null) ? Std.int(msg[7]) : -1;
			var noteData:Int = (msg.length > 8 && msg[8] != null) ? Std.int(msg[8]) : Std.int(msg[1]);
			var line:StrumLine = lineIdx >= 0 ? getOnlineStrumLineByIndex(lineIdx) : null;
			if (line == null) {
				var lines = getOnlineStrumLinesForSide(player.bfSide);
				if (lines.length == 0) return;
				line = lines[0];
			}
			gameAndCharsCall("onOnlineNoteHit", [sid, msg]);
			// Teammates on the same side have their own note state; only mirror the other side.
			if (!line.cpu || !line.onlineRemote) return;
			var note = findOnlineNote(line, time, noteData, sustain);
			if (note == null) return;
			note.wasGoodHit = true;
			var strumIdx = note.strumID;
			var spr = line.members[strumIdx];
			if (spr != null) {
				spr.press(note.strumTime);
				if (msg[3] != null) gameAndCharsCall("onOnlineRating", [sid, msg[3]]);
			}
			if (!sustain) line.deleteNote(note);
			else note.updateSustainClip();
		});
		funkin.online.Online.onMessage("noteMiss", function(data:Dynamic) {
			if (!(data is Array) || (data:Array<Dynamic>).length < 2) return;
			var arr:Array<Dynamic> = data;
			var sid:String = arr[0];
			var msg:Array<Dynamic> = arr[1];
			if (msg == null || msg.length < 3 || sid == onlineSID) return;
			var player = funkin.online.Online.getPlayer(sid);
			if (player == null) return;
			var time:Float = cast msg[0];
			var sustain:Bool = msg[2] == true;
			var lineIdx:Int = (msg.length > 3 && msg[3] != null) ? Std.int(msg[3]) : -1;
			var noteData:Int = (msg.length > 4 && msg[4] != null) ? Std.int(msg[4]) : Std.int(msg[1]);
			var line:StrumLine = lineIdx >= 0 ? getOnlineStrumLineByIndex(lineIdx) : null;
			if (line == null) {
				var lines = getOnlineStrumLinesForSide(player.bfSide);
				if (lines.length == 0) return;
				line = lines[0];
			}
			gameAndCharsCall("onOnlineNoteMiss", [sid, msg]);
			if (!line.cpu || !line.onlineRemote) return;
			var note = findOnlineNote(line, time, noteData, sustain);
			if (note != null) line.deleteNote(note);
		});
	}
	private function sendOnlineReady() {
		if (onlineReadySent || !online) return;
		var self = funkin.online.Online.getSelf();
		if (self == null || !self.hasSong) return;
		onlineReadySent = true;
		funkin.online.OnlineClient.send("playerReady");
		funkin.online.OnlineClient.sendStatus("Ready - waiting for players");
		Logs.infos('[Online] Local player confirmed ready');
	}
	private function updateOnlineWaiting(elapsed:Float) {
		var self = funkin.online.Online.getSelf();
		if (onlineReadyText == null) return;
		var sb = new StringBuf();
		sb.add("WAITING FOR ALL PLAYERS\n\n");
		for (p in funkin.online.Online.getPlayers()) {
			var pl = p.player;
			var ready = pl.hasLoaded || pl.isReady || (p.sid == onlineSID && onlineReadySent);
			var status = ready ? "READY" : (pl.hasSong ? "WAITING" : "MISSING CHART");
			sb.add((p.sid == onlineSID ? "> " : "  ") + pl.name + " [" + (pl.bfSide ? "BF" : "DAD") + "] - " + status + "\n");
		}
		if (!onlineReadySent) {
			if (self == null || !self.hasSong) sb.add("\nWaiting for chart verification...");
			else sb.add("\nPress ACCEPT / ENTER to confirm you are ready");
			if (funkin.backend.system.Main.onlineAutoStart && self != null && self.hasSong) {
				onlineAutoReadyDelay -= elapsed;
				if (onlineAutoReadyDelay <= 0) sendOnlineReady();
			}
		} else sb.add("\nYou are ready. Waiting for all players to load...");
		if (funkin.online.OnlineClient.lastAlert != null && funkin.online.OnlineClient.lastAlert != "")
			sb.add("\n\n" + funkin.online.OnlineClient.lastAlert);
		onlineReadyText.text = sb.toString();
		if (!onlineReadySent && self != null && self.hasSong && (controls.ACCEPT || FlxG.keys.justPressed.ENTER))
			sendOnlineReady();
	}

	private function updateOnlineScoreboard(elapsed:Float) {
		if (onlineCam == null) return;
		onlineScoreTimer += elapsed;
		if (onlineScoreTimer < 0.2) return;
		onlineScoreTimer = 0;
		var active:Map<String, Bool> = new Map();
		var opponents:Array<{sid:String, text:FunkinText, ox:Float}> = [];
		var bfs:Array<{sid:String, text:FunkinText, ox:Float}> = [];
		for (p in funkin.online.Online.getPlayers()) {
			active.set(p.sid, true);
			var pl = p.player;
			var text = onlineScoreTexts.get(p.sid);
			if (text == null) {
				text = new FunkinText(10, 10, 600, "", 16);
				text.scrollFactor.set();
				text.cameras = [onlineCam];
				add(text);
				onlineScoreTexts.set(p.sid, text);
			}
			text.text = (p.sid == onlineSID ? "> " : "") + pl.name + " [" + (pl.bfSide ? "BF" : "DAD") + "] Score " + pl.score + " | Miss " + pl.misses + " | Acc " + funkin.online.Online.getPlayerAccuracyPercent(pl) + "%" + (pl.hasEnded ? " | DONE" : "");
			var ox:Float = pl.ox == null ? 0 : cast pl.ox;
			if (pl.bfSide) bfs.push({sid:p.sid, text:text, ox:ox});
			else opponents.push({sid:p.sid, text:text, ox:ox});
		}
		var removeList:Array<String> = [];
		for (sid in onlineScoreTexts.keys()) if (!active.exists(sid)) removeList.push(sid);
		for (sid in removeList) {
			var text = onlineScoreTexts.get(sid);
			onlineScoreTexts.remove(sid);
			if (text != null) remove(text, true);
		}
		var maxW:Float = Math.min(600, FlxG.width * 0.47);
		opponents.sort(function(a, b) return a.ox < b.ox ? -1 : (a.ox > b.ox ? 1 : 0));
		bfs.sort(function(a, b) return a.ox < b.ox ? -1 : (a.ox > b.ox ? 1 : 0));
		for (i in 0...opponents.length) {
			var t = opponents[i].text;
			t.fieldWidth = maxW;
			t.alignment = LEFT;
			t.x = 10;
			t.y = 10 + i * 22;
		}
		for (i in 0...bfs.length) {
			var t = bfs[i].text;
			t.fieldWidth = maxW;
			t.alignment = RIGHT;
			t.x = FlxG.width - maxW - 10;
			t.y = 10 + i * 22;
		}
	}

	private function updateOnlineHold() {
		var held = false;
		for (strumLine in strumLines.members) {
			if (strumLine == null || strumLine.cpu) continue;
			for (spr in strumLine.members) {
				if (spr != null && spr.__getPressed(strumLine)) { held = true; break; }
			}
			if (held) break;
		}
		if (held != onlineLastHold) {
			onlineLastHold = held;
			funkin.online.OnlineClient.send("noteHold", held);
		}
	}

	#end

	// GETTERS & SETTERS
	#if REGION
	private inline function get_player():StrumLine
		return playerStrums;
	private inline function set_player(s:StrumLine):StrumLine
		return playerStrums = s;

	private inline function get_cpu():StrumLine
		return cpuStrums;
	private inline function set_cpu(s:StrumLine):StrumLine
		return cpuStrums = s;

	private function get_boyfriend():Character {
		if (strumLines != null && strumLines.members[1] != null)
			return strumLines.members[1].characters[0];
		return null;
	}
	private function set_boyfriend(bf:Character):Character {
		if (strumLines != null && strumLines.members[1] != null)
			strumLines.members[1].characters = [bf];
		return bf;
	}
	private function set_bf(bf:Character):Character {
		if (strumLines != null && strumLines.members[1] != null)
			strumLines.members[1].characters = [bf];
		return bf;
	}
	private function get_bf():Character {
		if (strumLines != null && strumLines.members[1] != null)
			return strumLines.members[1].characters[0];
		return null;
	}
	private function get_dad():Character {
		if (strumLines != null && strumLines.members[0] != null)
			return strumLines.members[0].characters[0];
		return null;
	}
	private function set_dad(dad:Character):Character {
		if (strumLines != null && strumLines.members[0] != null)
			strumLines.members[0].characters = [dad];
		return dad;
	}
	private function get_gf():Character {
		if (strumLines != null && strumLines.members[2] != null)
			return strumLines.members[2].characters[0];
		return null;
	}
	private function set_gf(gf:Character):Character {
		if (strumLines != null && strumLines.members[2] != null)
			strumLines.members[2].characters = [gf];
		return gf;
	}
	private inline function get_cpuStrums():StrumLine
		return strumLines.members[0];
	private inline function set_cpuStrums(v:StrumLine):StrumLine
		return strumLines.members[0] = v;
	private inline function get_playerStrums():StrumLine
		return strumLines.members[1];
	private inline function set_playerStrums(v:StrumLine):StrumLine
		return strumLines.members[1] = v;
	private inline function get_gfSpeed():Int
		return (strumLines.members[2] != null && strumLines.members[2].characters[0] != null) ? strumLines.members[2].characters[0].beatInterval : 1;
	private inline function set_gfSpeed(v:Int):Int {
		if (strumLines.members[2] != null && strumLines.members[2].characters[0] != null)
			strumLines.members[2].characters[0].beatInterval = v;
		return v;
	}

	private inline static function get_campaignAccuracy()
		return campaignAccuracyCount == 0 ? 0 : campaignAccuracyTotal / campaignAccuracyCount;
	#end

	/**
	 * Load a week into PlayState.
	 * @param weekData Week Data
	 * @param difficulty Week Difficulty
	 */
	public static function loadWeek(weekData:WeekData, ?difficulty:String) {
		if (difficulty == null) difficulty = Flags.DEFAULT_DIFFICULTY;
		storyWeek = weekData;
		storyPlaylist = [for (e in weekData.songs) e.name];
		storyVariations = [for (e in weekData.songs) e.variation];
		isStoryMode = true;
		campaignScore = 0;
		campaignMisses = 0;
		campaignAccuracyTotal = 0;
		campaignAccuracyCount = 0;
		campaignHits = [];
		chartingMode = coopMode = opponentMode = false;
		__loadSong(storyPlaylist[0], difficulty, storyVariations[0]);
	}

	/**
	 * Loads a song into PlayState
	 * @param name Song name
	 * @param difficulty Chart difficulty (if invalid, will load an empty chart)
	 * @param variation Song Variation
	 * @param opponentMode Whenever opponent mode is on
	 * @param coopMode Whenever co-op mode is on.
	 */
	public static function loadSong(_name:String, ?_difficulty:String, ?_variation:Dynamic, _opponentMode:Bool = false, _coopMode:Bool = false) {
		_difficulty ??= Flags.DEFAULT_DIFFICULTY;
		if (_variation is Bool) { // vackward cumpatibshit
			_coopMode = _opponentMode;
			_opponentMode = cast _variation;
			_variation = null;
		}
		else if (!(_variation is String)) _variation = null;
		opponentMode = _opponentMode;
		coopMode = _coopMode;
		isStoryMode = chartingMode = false;
		__loadSong(_name, _difficulty, cast _variation);
	}

	/**
	 * (INTERNAL) Loads a song without resetting story mode/opponent mode/coop mode values.
	 * @param name Song name
	 * @param difficulty Chart difficulty
	 * @param variation Song Variation
	 */
	public static function __loadSong(_name:String, _difficulty:String, _variation:String) {
		difficulty = _difficulty;
		variation = _variation;
		seenCutscene = false;
		deathCounter = 0;

		SONG = Chart.parse(_name, _difficulty, _variation);
		fromMods = SONG.fromMods;
	}
}

final class ComboRating {
	public var percent:Float;
	public var rating:String;
	public var color:FlxColor;
	public var maxMisses:Float;  // Float since it could be Math.POSITIVE_INFINITY  - Nex

	public function new(?percent:Float, ?rating:String, ?color:FlxColor, ?misses:Float) {
		maxMisses = misses == null || Math.isNaN(misses) ? Math.POSITIVE_INFINITY : misses;
		this.percent = percent;
		this.rating = TranslationUtil.get('game.rating.$rating', rating);
		this.color = color;
	}
}

typedef PlayStateTransitionData = {
	var stage:String;
	var camX:Float;
	var camY:Float;
	var camFollowX:Float;
	var camFollowY:Float;
	var camZoom:Float;
	var ?skipTransIn:Bool;
}

class CamPosData {
	/**
	 * The camera position.
	**/
	public var pos:FlxPoint;
	/**
	 * The amount of characters that was involved in the calculation.
	**/
	public var amount:Int;

	public function new(pos:FlxPoint, amount:Int) {
		this.pos = pos;
		this.amount = amount;
	}

	/**
	 * Puts the position back into the pool, making it reusable.
	**/
	public function put() {
		if(pos == null) return;
		pos.put();
		pos = null;
	}
}
