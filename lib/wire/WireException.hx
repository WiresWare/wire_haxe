package wire;

/**
 * Typed error used by the Haxe port. The message text matches wire_dart and
 * wire-ts, and `code` carries the `WR:xxxx` prefix when the error has one.
 */
class WireException extends haxe.Exception {
    public var code(default, null):String;

    public function new(message:String, ?code:String, ?previous:haxe.Exception) {
        super(message, previous);
        this.code = code;
    }

    /** Error message for an arbitrary thrown value, used by error forwarding. */
    public static function messageOf(error:Dynamic):String {
        if (error == null) return 'null';
        if (Std.isOfType(error, haxe.Exception)) return cast(error, haxe.Exception).message;
        return Std.string(error);
    }
}
