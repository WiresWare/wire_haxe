package wire;

/** Middleware callback fired when a data listener throws. */
typedef WireDataOnError = (error:Dynamic, key:String, value:Dynamic) -> Void;
