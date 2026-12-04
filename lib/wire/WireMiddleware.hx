package wire;

/**
 * Middleware hook base class.
 *
 * All hooks are optional to override; the default `onReset` falls back to
 * `onData(key, previousValue, null)`, matching the wire-ts contract. Override
 * `onReset` with an empty body to silence reset notifications.
 *
 * Haxe has no cross-target Future in its standard library, so the Haxe port is
 * synchronous. Override a hook with asynchronous work and call the middleware
 * through your own scheduler if you need deferred completion.
 */
class WireMiddleware {
    public function new() {}

    public function onAdd(wire:Wire):Void {}

    public function onSend(signal:String, payload:Dynamic, scope:Dynamic):Void {}

    public function onRemove(signal:String, scope:Dynamic, listener:Dynamic):Void {}

    public function onData(key:String, prevValue:Dynamic, nextValue:Dynamic):Void {}

    public function onDataError(error:Dynamic, key:String, value:Dynamic):Void {}

    public function onReset(key:String, prevValue:Dynamic):Void {
        onData(key, prevValue, null);
    }
}
