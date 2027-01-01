package funkin.online.schema;

#if ONLINE_ENABLED

import io.colyseus.serializer.schema.types.*;

class CustomPlayer extends CustomPerson {
	@:type("number")
	public var ox:Dynamic = 0;

	@:type("number")
	public var score:Dynamic = 0;

	@:type("number")
	public var misses:Dynamic = 0;

	@:type("number")
	public var sicks:Dynamic = 0;

	@:type("number")
	public var goods:Dynamic = 0;

	@:type("number")
	public var bads:Dynamic = 0;

	@:type("number")
	public var shits:Dynamic = 0;

	@:type("number")
	public var maxCombo:Dynamic = 0;

	@:type("boolean")
	public var bfSide:Bool = false;

	@:type("boolean")
	public var hasEnded:Bool = false;

	@:type("boolean")
	public var isReady:Bool = false;

	@:type("boolean")
	public var noteHold:Bool = false;

	@:type("map", "string")
	public var gameplaySettings:MapSchema<String> = new MapSchema<String>();
}
#end
