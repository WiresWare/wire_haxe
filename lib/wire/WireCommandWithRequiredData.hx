package wire;

/**
 * Command that declares the keys it needs before it can run.
 *
 * Dart exposes `whenReady` as a Future; the synchronous Haxe port exposes a
 * Bool plus `requiredData`, which throws with the same missing-data error when
 * a required key is absent.
 */
class WireCommandWithRequiredData<T> extends WireCommandWithData<T> {
    var _requiredKeys:Array<String>;

    public var whenReady(get, null):Bool;
    public var requiredData(get, null):Map<String, Dynamic>;

    public function new(?requiredKeys:Array<String>) {
        super();
        _requiredKeys = requiredKeys == null ? [] : requiredKeys;
    }

    function get_whenReady():Bool {
        for (key in _requiredKeys) {
            if (!has(key)) return false;
        }
        return true;
    }

    function get_requiredData():Map<String, Dynamic> {
        return getMany(_requiredKeys);
    }
}
