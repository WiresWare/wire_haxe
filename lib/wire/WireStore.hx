package wire;

/** Data container layer: one WireData instance per string key. */
class WireStore {
    private final _map:Map<String, WireData<Dynamic>> = new Map<String, WireData<Dynamic>>();

    public function new() {}

    public function has(key:String):Bool return _map.exists(key);

    public function get<T>(key:String):WireData<T> return cast _map.get(key);

    public function create<T>(key:String, onReset:WireDataOnReset, onError:WireDataOnError):WireData<T> {
        var data = new WireData<Dynamic>(key, remove, onReset, onError);
        _map.set(key, data);
        return cast data;
    }

    public function remove(key:String):Bool return _map.remove(key) != null;

    public function clear():Void {
        var values:Array<WireData<Dynamic>> = [];
        for (data in _map) values.push(data);
        for (data in values) data.remove(true);
        _map.clear();
    }
}
