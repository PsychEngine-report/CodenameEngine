package funkin.online.schema;

#if ONLINE_ENABLED

import io.colyseus.serializer.schema.Schema;
import io.colyseus.serializer.schema.types.*;

/**
 * Colyseus schema mirroring the server's ColorArray.
 * Keep the field order identical to the server schema (used by the Colyseus decoder).
 */
class ColorArray extends Schema {
	@:type("array", "number")
	public var value:ArraySchema<Dynamic> = new ArraySchema<Dynamic>();
}
#end
