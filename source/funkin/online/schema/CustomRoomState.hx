package funkin.online.schema;

#if ONLINE_ENABLED

import io.colyseus.serializer.schema.Schema;
import io.colyseus.serializer.schema.types.*;

class CustomRoomState extends Schema {
	@:type("string")
	public var song:String = "";

	@:type("string")
	public var folder:String = "";

	@:type("number")
	public var diff:Dynamic = 1;

	@:type("array", "string")
	public var diffList:ArraySchema<String> = new ArraySchema<String>();

	@:type("string")
	public var modDir:String = "";

	@:type("string")
	public var modURL:String = "";

	@:type("string")
	public var host:String = "";

	@:type("map", CustomPerson)
	public var spectators:MapSchema<CustomPerson> = new MapSchema<CustomPerson>();

	@:type("map", CustomPlayer)
	public var players:MapSchema<CustomPlayer> = new MapSchema<CustomPlayer>();

	@:type("boolean")
	public var isPrivate:Bool = true;

	@:type("boolean")
	public var isStarted:Bool = false;

	@:type("boolean")
	public var anarchyMode:Bool = false;

	@:type("boolean")
	public var allPlayersChoose:Bool = false;

	@:type("number")
	public var health:Dynamic = 0;

	@:type("map", "string")
	public var gameplaySettings:MapSchema<String> = new MapSchema<String>();

	@:type("number")
	public var winCondition:Dynamic = 0;

	@:type("boolean")
	public var teamMode:Bool = false;

	@:type("boolean")
	public var royalMode:Bool = false;

	@:type("boolean")
	public var royalModeDadSide:Bool = false;
}
#end
