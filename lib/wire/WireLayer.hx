package wire;

import wire.WireConstant;
import wire.WireException;
import wire.WireSendError;
import wire.WireSendResults;

/**
 * Communication layer: wires indexed by id and by signal.
 * Formerly named `WireLayer`; the class keeps that name as the canonical Haxe
 * spelling of Dart's `WireCommunicateLayer`.
 */
class WireLayer {
    private final _wireById:Map<Int, Wire> = new Map<Int, Wire>();
    private final _idsBySignal:Map<String, Array<Int>> = new Map<String, Array<Int>>();

    public function new() {}

    public function add(wire:Wire):Wire {
        var wireId = wire.id;
        var signal = wire.signal;
        if (_wireById.exists(wireId)) {
            throw new WireException(WireConstant.ERROR__WIRE_ALREADY_REGISTERED + Std.string(wireId), 'WR:1001');
        }
        _wireById.set(wireId, wire);
        if (!_idsBySignal.exists(signal)) _idsBySignal.set(signal, []);
        _idsBySignal.get(signal).push(wireId);
        return wire;
    }

    public function hasSignal(signal:String):Bool return _idsBySignal.exists(signal);

    public function hasWire(wire:Wire):Bool return wire != null && _wireById.exists(wire.id);

    public function send(signal:String, payload:Dynamic = null, scope:Dynamic = null):WireSendResults {
        var results:Array<Dynamic> = [];
        if (hasSignal(signal)) {
            var ids = _idsBySignal.get(signal).copy();
            for (wireId in ids) {
                if (!_wireById.exists(wireId)) continue;
                var result = _transferOnWire(wireId, payload, scope);
                if (result != null) results.push(result);
            }
        }
        return new WireSendResults(results, !hasSignal(signal));
    }

    function _transferOnWire(wireId:Int, payload:Dynamic, scope:Dynamic):Dynamic {
        if (!_wireById.exists(wireId)) return null;
        var wire = _wireById.get(wireId);
        if (scope != null && wire.scope != scope) return null;
        var result:Dynamic = null;
        try {
            if (wire.withReplies) {
                // Remove before invoking the listener so a re-entrant send
                // cannot trigger an exhausted wire again.
                if (wire.replies == 1) _removeWire(wire, false);
                wire.replies--;
            }
            result = wire.transfer(payload);
        } catch (e:Dynamic) {
            result = new WireSendError(
                WireConstant.ERROR__ERROR_DURING_PROCESSING_SEND,
                new WireException(WireException.messageOf(e))
            );
        }
        // An exhausted wire is cleared whether or not its listener threw.
        if (!_wireById.exists(wireId)) wire.clear();
        return result;
    }

    /**
     * Remove wires matching all supplied filters. Returns true only if the
     * signal existed and at least one wire was actually removed.
     */
    public function remove(signal:String, ?scope:Dynamic, ?listener:WireListener):Bool {
        var exists = hasSignal(signal);
        var hasMatchingWiresToRemove = false;
        if (exists) {
            var listToRemove:Array<Wire> = [];
            for (wireId in _idsBySignal.get(signal)) {
                if (!_wireById.exists(wireId)) continue;
                var wire = _wireById.get(wireId);
                var isWrongScope = scope != null && scope != wire.scope;
                var isWrongListener = listener != null && !wire.listenerEqual(listener);
                if (isWrongScope || isWrongListener) continue;
                listToRemove.push(wire);
            }
            hasMatchingWiresToRemove = listToRemove.length > 0;
            if (hasMatchingWiresToRemove) {
                for (wire in listToRemove) _removeWire(wire);
            }
        }
        return exists && hasMatchingWiresToRemove;
    }

    public function clear():Void {
        var wires:Array<Wire> = [];
        for (wire in _wireById) wires.push(wire);
        for (wire in wires) _removeWire(wire);
        _wireById.clear();
        _idsBySignal.clear();
    }

    function _removeWire(wire:Wire, clear:Bool = true):Bool {
        var wireId = wire.id;
        var signal = wire.signal;
        _wireById.remove(wireId);
        var idsForSignal = _idsBySignal.get(signal);
        if (idsForSignal == null) return true;
        idsForSignal.remove(wireId);
        var noMoreSignals = idsForSignal.length == 0;
        if (noMoreSignals) _idsBySignal.remove(signal);
        if (clear) wire.clear();
        return noMoreSignals;
    }

    public function getBySignal(signal:String):Array<Wire> {
        if (!hasSignal(signal)) return [];
        var result:Array<Wire> = [];
        for (wireId in _idsBySignal.get(signal)) {
            if (_wireById.exists(wireId)) result.push(_wireById.get(wireId));
        }
        return result;
    }

    public function getByScope(scope:Dynamic):Array<Wire> {
        var result:Array<Wire> = [];
        for (wire in _wireById) {
            if (wire.scope == scope) result.push(wire);
        }
        return result;
    }

    public function getByListener(listener:WireListener):Array<Wire> {
        var result:Array<Wire> = [];
        for (wire in _wireById) {
            if (wire.listenerEqual(listener)) result.push(wire);
        }
        return result;
    }

    public function getByWireId(wireId:Int):Null<Wire> {
        return _wireById.exists(wireId) ? _wireById.get(wireId) : null;
    }
}
