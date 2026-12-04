package wire;

/** Haxe equivalent of Dart's `WireMixinWithDatabase`. */
class WireDatabaseMixin {
    public var databaseService(default, null):WireDatabaseService;

    public function new(databaseService:WireDatabaseService) {
        this.databaseService = databaseService;
    }

    public function exist(key:String):Bool return databaseService.exist(key);

    public function retrieve(key:String):Dynamic return databaseService.retrieve(key);

    /** Delete on null, persist primitives as strings and objects as JSON. */
    public function persist(key:String, value:Dynamic):Void {
        try {
            if (value == null) {
                delete(key);
                return;
            }
            databaseService.save(key, isPrimitive(value) ? Std.string(value) : haxe.Json.stringify(value));
        } catch (e:Dynamic) {
            // A persistence failure must not corrupt the caller's state.
        }
    }

    public function delete(key:String):Void {
        if (exist(key)) databaseService.delete(key);
    }

    public static function isPrimitive(value:Dynamic):Bool {
        return value == null
            || Std.isOfType(value, String)
            || Std.isOfType(value, Int)
            || Std.isOfType(value, Float)
            || Std.isOfType(value, Bool);
    }
}
