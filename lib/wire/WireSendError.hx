package wire;

/** Captures a listener failure produced while sending a signal. */
class WireSendError {
    public var message(default, null):String;
    public var error(default, null):Dynamic;

    public function new(message:String, error:Dynamic) {
        this.message = message;
        this.error = error;
    }

    public function toString():String {
        return message + ' (' + WireException.messageOf(error) + ')';
    }
}
