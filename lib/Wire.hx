package;

import wire.WireConstant;
import wire.WireData;
import wire.WireDataGetter;
import wire.WireDataLockToken;
import wire.WireException;
import wire.WireLayer;
import wire.WireListener;
import wire.WireMiddleware;
import wire.WireMiddlewaresLayer;
import wire.WireSendResults;
import wire.WireStore;
import wire.WireValueFunction;

/**
 * Wire - communication and data container layers built from string keys.
 *
 * Haxe has no cross-target Future in its standard library, so this port is
 * synchronous. It implements the behavior contract shared with wire_dart and
 * wire-ts; async call sites simply invoke these methods directly.
 */
#if js
@:expose('WireJS')
#else
@:expose
#end
class Wire {
    static private var _INDEX:Int = 0;
    static final _LAYER:WireLayer = new WireLayer();
    static final _STORE:WireStore = new WireStore();
    static final _MIDDLEWARES:WireMiddlewaresLayer = new WireMiddlewaresLayer();

    var _signal:String;
    var _scope:Dynamic;
    var _listener:WireListener;
    var _id:Int;

    public var signal(get, null):String;
    public var scope(get, null):Dynamic;
    public var listener(get, null):WireListener;
    public var id(get, null):Int;
    public var replies(get, set):Int;
    public var withReplies(get, null):Bool;

    public function new(scope:Dynamic, signal:String, listener:WireListener, replies:Int = 0) {
        _scope = scope;
        _signal = signal;
        _listener = listener;
        _id = ++_INDEX;
        this.replies = replies;
    }

    function get_signal():String return _signal;
    function get_scope():Dynamic return _scope;
    function get_listener():WireListener return _listener;
    function get_id():Int return _id;

    function get_replies():Int return repliesValue;
    function set_replies(value:Int):Int {
        repliesValue = value;
        withRepliesValue = value > 0;
        return value;
    }

    function get_withReplies():Bool return withRepliesValue;

    private var repliesValue:Int = 0;
    private var withRepliesValue:Bool = false;

    /** Invoke the associated listener. */
    public function transfer(payload:Dynamic):Dynamic {
        if (_listener == null) throw new WireException(WireConstant.ERROR__LISTENER_IS_NULL, 'WR:3000');
        return _listener(payload, _id);
    }

    public function listenerEqual(listener:WireListener):Bool {
        return _listener == listener;
    }

    /** Nullify scope and listener, keeping id and signal for diagnostics. */
    public function clear():Void {
        _scope = null;
        _listener = null;
    }

    public static function attach(wire:Wire):Void {
        _LAYER.add(wire);
    }

    public static function detach(wire:Wire):Bool {
        return remove(wire.signal, wire.scope);
    }

    /** Create a wire and attach it, notifying middleware first. */
    public static function add(scope:Dynamic, signal:String, listener:WireListener, replies:Int = 0):Wire {
        var wire = new Wire(scope, signal, listener, replies);
        _MIDDLEWARES.onAdd(wire);
        attach(wire);
        return wire;
    }

    /** Register many signals at once. */
    public static function addMany(scope:Dynamic, signalToHandlerMap:Map<String, WireListener>):Array<Wire> {
        var result:Array<Wire> = [];
        for (signal in signalToHandlerMap.keys()) {
            result.push(add(scope, signal, signalToHandlerMap.get(signal)));
        }
        return result;
    }

    public static function has(?signal:String, ?wire:Wire):Bool {
        if (signal != null) return _LAYER.hasSignal(signal);
        if (wire != null) return _LAYER.hasWire(wire);
        return false;
    }

    /** Send a signal; middleware runs before listeners. */
    public static function send(signal:String, payload:Dynamic = null, scope:Dynamic = null):WireSendResults {
        _MIDDLEWARES.onSend(signal, payload, scope);
        return _LAYER.send(signal, payload, scope);
    }

    /** Clear wires and data, optionally middleware as well. */
    public static function purge(withMiddleware:Bool = false):Void {
        _LAYER.clear();
        _STORE.clear();
        if (withMiddleware) _MIDDLEWARES.clear();
    }

    /** Remove wires matching all supplied filters (signal > scope > listener). */
    public static function remove(?signal:String, ?scope:Dynamic, ?listener:WireListener):Bool {
        if (signal != null) {
            var existed = _LAYER.remove(signal, scope, listener);
            if (existed) _MIDDLEWARES.onRemove(signal, scope, listener);
            return existed;
        }
        if (scope != null) {
            var removed = false;
            for (wire in _LAYER.getByScope(scope)) {
                if (_removeAllBySignal(wire.signal, scope, listener)) removed = true;
            }
            return removed;
        }
        if (listener != null) {
            var removed = false;
            for (wire in _LAYER.getByListener(listener)) {
                if (_removeAllBySignal(wire.signal, wire.scope, listener)) removed = true;
            }
            return removed;
        }
        return false;
    }

    static function _removeAllBySignal(signal:String, scope:Dynamic, listener:WireListener):Bool {
        var existed = _LAYER.remove(signal, scope, listener);
        if (existed) _MIDDLEWARES.onRemove(signal, scope, listener);
        return existed;
    }

    public static function middleware(value:WireMiddleware):Void {
        if (!_MIDDLEWARES.has(value)) {
            _MIDDLEWARES.add(value);
        } else {
            throw new WireException(WireConstant.ERROR__MIDDLEWARE_EXISTS + Std.string(value), 'WR:2001');
        }
    }

    /** Combine matches by signal, scope, listener and wire id (no dedup). */
    public static function get(?signal:String, ?scope:Dynamic, ?listener:WireListener, ?wireId:Int):Array<Wire> {
        var result:Array<Wire> = [];
        if (signal != null) result = result.concat(_LAYER.getBySignal(signal));
        if (scope != null) result = result.concat(_LAYER.getByScope(scope));
        if (listener != null) result = result.concat(_LAYER.getByListener(listener));
        if (wireId != null) {
            var wire = _LAYER.getByWireId(wireId);
            if (wire != null) result.push(wire);
        }
        return result;
    }

    /** Canonical lookup by wire id. */
    public static function getByWireId(wireId:Int):Null<Wire> {
        return _LAYER.getByWireId(wireId);
    }

    /** Access the data container; passing `value` updates it. */
    public static function data<T>(key:String, ?value:Dynamic, ?getter:WireDataGetter<T>):WireData<T> {
        var onReset = function(k:String, previous:Dynamic) { _MIDDLEWARES.onReset(k, previous); };
        var onError = function(error:Dynamic, k:String, value:Dynamic) { _MIDDLEWARES.onDataError(error, k, value); };
        var data:WireData<T>;
        if (_STORE.has(key)) {
            data = cast _STORE.get(key);
        } else {
            data = cast _STORE.create(key, onReset, onError);
        }

        if (getter != null) data.getter = getter;

        if (value != null) {
            if (data.isGetter) {
                throw new WireException(WireConstant.ERROR__VALUE_IS_NOT_ALLOWED_TOGETHER_WITH_GETTER, 'WR:3004');
            }
            var prevValue = data.isSet ? data.value : null;
            var nextValue = Reflect.isFunction(value)
                ? cast(value:WireValueFunction<T>)(cast prevValue)
                : value;
            _MIDDLEWARES.onData(key, prevValue, nextValue);
            data.value = cast nextValue;
        }
        return data;
    }

    static function typeName(instance:Dynamic):String {
        var cls = Type.getClass(instance);
        return cls == null ? Std.string(instance) : Type.getClassName(cls);
    }

    /** Store a locked instance keyed by its runtime class name. */
    public static function put<T>(instance:T, ?lock:WireDataLockToken):T {
        var key = typeName(instance);
        var data = Wire.data(key);
        if (data.isSet && data.isLocked) {
            throw new WireException(WireConstant.ERROR__CANT_PUT_ALREADY_EXISTING_INSTANCE, 'WR:4001');
        }
        var stored = Wire.data(key, instance);
        stored.lock(lock == null ? new WireDataLockToken() : lock);
        return instance;
    }

    /**
     * Retrieve an instance stored by `put`. Haxe generics are erased at
     * runtime, so pass the class token (`Wire.find(MyClass)`); `findByKey`
     * accepts the string key directly.
     */
    public static function find<T>(type:Class<Dynamic>):T {
        return findByKey(Type.getClassName(type));
    }

    public static function findByKey<T>(key:String):T {
        var data = Wire.data(key);
        if (!data.isSet) {
            throw new WireException(WireConstant.ERROR__CANT_FIND_INSTANCE_NULL, 'WR:4002');
        }
        return cast data.value;
    }
}
