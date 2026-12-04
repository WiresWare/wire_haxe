package wire;

import wire.WireConstant;
import wire.WireDataListenersExecutionMode;

/**
 * Observable container for one data key.
 *
 * The Haxe port is synchronous: `refresh`, `reset` and `remove` complete before
 * they return. `refreshWith(value)` is the explicit-value form; plain
 * `refresh()` notifies with the stored value (Haxe optional arguments cannot
 * distinguish an omitted argument from an explicit `null`).
 */
#if js
@:expose('WireDataJS')
#else
@:expose
#end
class WireData<T> {
    private var _key:String;
    private var _value:Null<T>;
    private var _onRemove:Null<String->Void>;
    private var _onReset:Null<WireDataOnReset>;
    private var _onError:Null<WireDataOnError>;
    private var _getter:Null<WireDataGetter<T>>;
    private var _lockToken:Null<WireDataLockToken>;
    private var _listeners:Array<WireDataListener> = [];
    private var _mode:WireDataListenersExecutionMode = SEQUENTIAL;

    public var key(get, null):String;
    public var isSet(get, null):Bool;
    public var isLocked(get, null):Bool;
    public var isGetter(get, null):Bool;
    public var numberOfListeners(get, null):Int;
    public var listenersExecutionMode(get, set):WireDataListenersExecutionMode;
    public var getter(get, set):Null<WireDataGetter<T>>;
    public var value(get, set):Null<T>;

    public function new(key:String, onRemove:String->Void, onReset:WireDataOnReset, onError:WireDataOnError) {
        this._key = key;
        this._onRemove = onRemove;
        this._onReset = onReset;
        this._onError = onError;
    }

    function get_key():String return _key;
    function get_isSet():Bool return _value != null;
    function get_isLocked():Bool return _lockToken != null;
    function get_isGetter():Bool return _getter != null;
    function get_numberOfListeners():Int return _listeners.length;

    function get_listenersExecutionMode():WireDataListenersExecutionMode return _mode;
    function set_listenersExecutionMode(mode:WireDataListenersExecutionMode):WireDataListenersExecutionMode {
        _mode = mode;
        return mode;
    }

    function get_getter():Null<WireDataGetter<T>> return _getter;
    function set_getter(fn:WireDataGetter<T>):WireDataGetter<T> {
        _getter = fn;
        if (!isLocked) lock(new WireDataLockToken());
        return fn;
    }

    function get_value():Null<T> return isGetter ? _getter(this) : _value;

    function set_value(input:Null<T>):Null<T> {
        _guardian();
        _value = input;
        refresh();
        return _value;
    }

    /** Lock writes with `token`. A second, different token is rejected. */
    public function lock(token:WireDataLockToken):Bool {
        var locked = !isLocked || _lockToken.equal(token);
        if (locked) _lockToken = token;
        return locked;
    }

    /** Unlock with the matching token; unlocking an already open container succeeds. */
    public function unlock(token:WireDataLockToken):Bool {
        var opened = (isLocked && _lockToken.equal(token)) || !isLocked;
        if (opened) _lockToken = null;
        return opened;
    }

    /** Notify subscribers with the current value. */
    public function refresh():Void {
        _refresh(_value);
    }

    /** Notify subscribers with an explicit value, including `null`. */
    public function refreshWith(value:Dynamic):Void {
        _refresh(cast value);
    }

    function _refresh(value:Null<T>):Void {
        if (_listeners.length == 0) return;
        var snapshot = _listeners.copy();
        if (_mode == PARALLEL) {
            var errors:Array<Dynamic> = [];
            for (listener in snapshot) {
                var error = _call(listener, value);
                if (error != null) errors.push(error);
            }
            for (error in errors) _report(error, value);
        } else {
            for (listener in snapshot) {
                var error = _call(listener, value);
                if (error != null) _report(error, value);
            }
        }
    }

    function _call(listener:WireDataListener, value:Null<T>):Dynamic {
        // A listener unsubscribed during refresh must not be called.
        if (!hasListener(listener)) return null;
        try {
            listener(value);
            return null;
        } catch (e:Dynamic) {
            return e;
        }
    }

    function _report(error:Dynamic, value:Null<T>):Void {
        if (_onError != null) _onError(error, _key, value);
    }

    /** Clear the value, notify middleware, then refresh subscribers. */
    public function reset():Void {
        _guardian();
        var previousValue = _value;
        _value = null;
        if (_onReset != null) _onReset(_key, previousValue);
        refresh();
    }

    /** Remove the container from its store; `clean` skips the lock guardian. */
    public function remove(clean:Bool = false):Void {
        if (!clean) _guardian();
        _lockToken = null;
        reset();
        if (_onRemove != null) _onRemove(_key);
        _onRemove = null;
        _onReset = null;
        _onError = null;
        _listeners = [];
    }

    function _guardian():Void {
        if (isLocked) {
            throw new WireException(isGetter ? WireConstant.ERROR__DATA_IS_GETTER : WireConstant.ERROR__DATA_IS_LOCKED);
        }
    }

    /** Subscribe to updates. Getter-backed data cannot be subscribed to. */
    public function subscribe(listener:WireDataListener):WireData<T> {
        if (isGetter) throw new WireException(WireConstant.ERROR__SUBSCRIBE_TO_DATA_GETTER);
        if (!hasListener(listener)) _listeners.push(listener);
        return this;
    }

    /**
     * Unsubscribe one listener or, when omitted, all listeners.
     * `immediate` is kept for API parity; the synchronous Haxe implementation
     * always removes immediately.
     */
    public function unsubscribe(?listener:WireDataListener, immediate:Bool = false):WireData<T> {
        if (isGetter) throw new WireException(WireConstant.ERROR__SUBSCRIBE_TO_DATA_GETTER);
        if (listener != null) {
            if (hasListener(listener)) _listeners.remove(listener);
        } else {
            _listeners = [];
        }
        return this;
    }

    public function hasListener(listener:WireDataListener):Bool {
        return _listeners.indexOf(listener) >= 0;
    }
}
