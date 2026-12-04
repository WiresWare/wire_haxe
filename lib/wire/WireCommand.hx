package wire;

/**
 * Command base class. Haxe has no abstract classes; calling `execute` on the
 * base returns null and derived commands are expected to override it.
 */
class WireCommand<T> extends WireDataAccess {
    public function new() {
        super();
    }

    public function execute():Null<T> return null;
}
