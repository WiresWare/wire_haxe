package wire;

/**
 * Debug middleware, in development. Not required by the stable contract.
 */
class WireViewerMiddleware extends WireMiddleware {
    public function new() {
        super();
    }

    override public function onAdd(wire:Wire):Void {
        trace('> WireViewerMiddleware -> onAdd: signal = ' + wire.signal + ' | scope = ' + Std.string(wire.scope));
    }

    override public function onData(key:String, prevValue:Dynamic, nextValue:Dynamic):Void {
        trace('> WireViewerMiddleware -> onData - key: ' + key + ' | value: ' + Std.string(nextValue) + '-' + Std.string(prevValue));
    }

    override public function onRemove(signal:String, scope:Dynamic, listener:Dynamic):Void {
        trace('> WireViewerMiddleware -> onRemove: signal = ' + signal + ' | ' + Std.string(scope) + ' | ' + Std.string(listener));
    }

    override public function onSend(signal:String, payload:Dynamic, scope:Dynamic):Void {
        trace('> WireViewerMiddleware -> onSend: signal = ' + signal + ' | data = ' + Std.string(payload) + ' | scope = ' + Std.string(scope));
    }

    override public function onDataError(error:Dynamic, key:String, value:Dynamic):Void {
        trace('> WireViewerMiddleware -> onDataError: key = ' + key + ' | ' + WireException.messageOf(error));
    }

    override public function onReset(key:String, prevValue:Dynamic):Void {
        trace('> WireViewerMiddleware -> onReset: key = ' + key + ' | value = ' + Std.string(prevValue));
    }
}
