package funkin.online.schema;

#if ONLINE_ENABLED

import io.colyseus.serializer.schema.Schema;
import io.colyseus.serializer.schema.types.*;

class Person extends Schema {
	@:type("string")
	public var name:String = "";

	@:type("number")
	public var ping:Dynamic = 0;

	@:type("boolean")
	public var hasSong:Bool = false;

	@:type("boolean")
	public var hasLoaded:Bool = false;

	@:type("boolean")
	public var verified:Bool = false;

	@:type("string")
	public var status:String = "";
}
#end
