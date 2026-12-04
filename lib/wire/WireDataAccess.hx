package wire;

import wire.WireConstant;
import wire.WireException;

/**
 * Haxe equivalent of Dart's `WireMixinWithWireData`. Haxe has no mixins, so
 * the behavior lives in a base class that command utilities extend.
 */
class WireDataAccess {
    public function new() {}

    public function hasNot(dataKey:String):Bool return !has(dataKey);

    public function has(dataKey:String):Bool return Wire.data(dataKey).isSet;

    public function get<T>(dataKey:String):T {
        if (!has(dataKey)) {
            throw new WireException(WireConstant.missingData(dataKey));
        }
        return cast Wire.data(dataKey).value;
    }

    public function getMany(many:Array<String>):Map<String, Dynamic> {
        var result = new Map<String, Dynamic>();
        for (key in many) result.set(key, get(key));
        return result;
    }

    /** Write `data`, or refresh subscribers with `null` when data is omitted. */
    public function update<T>(dataKey:String, ?data:T, refresh:Bool = true):Void {
        if (data != null) {
            Wire.data(dataKey, data);
        } else if (refresh) {
            Wire.data(dataKey).refreshWith(null);
        }
    }

    public function reset(dataKey:String):Void {
        if (has(dataKey)) Wire.data(dataKey).reset();
    }

    public function remove(dataKey:String):Void {
        if (has(dataKey)) Wire.data(dataKey).remove();
    }
}
