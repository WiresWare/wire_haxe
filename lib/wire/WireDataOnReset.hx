package wire;

/** Middleware callback fired when WireData is reset. */
typedef WireDataOnReset = (key:String, previousValue:Dynamic) -> Void;
