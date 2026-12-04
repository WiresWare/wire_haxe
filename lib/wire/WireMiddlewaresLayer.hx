package wire;

/** Registry and dispatcher for WireMiddleware hooks. */
class WireMiddlewaresLayer {
    private final _list:Array<WireMiddleware> = [];

    public function new() {}

    public function has(middleware:WireMiddleware):Bool return _list.indexOf(middleware) >= 0;

    public function add(middleware:WireMiddleware):Void _list.push(middleware);

    public function clear():Void _list.splice(0, _list.length);

    public function onAdd(wire:Wire):Void {
        _each(function(m:WireMiddleware) m.onAdd(wire));
    }

    public function onSend(signal:String, payload:Dynamic, scope:Dynamic):Void {
        _each(function(m:WireMiddleware) m.onSend(signal, payload, scope));
    }

    public function onRemove(signal:String, ?scope:Dynamic, ?listener:Dynamic):Void {
        _each(function(m:WireMiddleware) m.onRemove(signal, scope, listener));
    }

    public function onData(key:String, prevValue:Dynamic, nextValue:Dynamic):Void {
        _each(function(m:WireMiddleware) m.onData(key, prevValue, nextValue));
    }

    public function onDataError(error:Dynamic, key:String, value:Dynamic):Void {
        _each(function(m:WireMiddleware) m.onDataError(error, key, value));
    }

    public function onReset(key:String, prevValue:Dynamic):Void {
        // WireMiddleware.onReset has a default fallback to onData(key, prev, null).
        _each(function(m:WireMiddleware) m.onReset(key, prevValue));
    }

    function _each(notify:WireMiddleware->Void):Void {
        for (middleware in _list.copy()) {
            try {
                notify(middleware);
            } catch (e:Dynamic) {
                // A broken middleware must not corrupt Wire state.
            }
        }
    }
}
