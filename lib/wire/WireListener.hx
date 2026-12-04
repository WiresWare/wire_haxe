package wire;

/** Listener invoked by a Wire. Return values are collected by `Wire.send`. */
typedef WireListener = (payload:Dynamic, wireId:Int) -> Dynamic;
