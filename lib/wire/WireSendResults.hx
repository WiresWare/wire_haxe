package wire;

/** Result of a `Wire.send` call. */
class WireSendResults {
    public var list(default, null):Array<Dynamic>;
    public var signalHasNoSubscribers(default, null):Bool;

    public function new(list:Array<Dynamic>, ?signalHasNoSubscribers:Bool = false) {
        this.list = list;
        this.signalHasNoSubscribers = signalHasNoSubscribers;
    }

    public var hasError(get, null):Bool;
    public var errors(get, null):Array<WireSendError>;
    public var errorsString(get, null):String;

    function get_hasError():Bool return errors.length > 0;

    function get_errors():Array<WireSendError> {
        var result:Array<WireSendError> = [];
        for (item in list) {
            if (Std.isOfType(item, WireSendError)) result.push(cast item);
        }
        return result;
    }

    function get_errorsString():String {
        return errors.map(function(error:WireSendError):String return error.toString()).join('\n');
    }
}
