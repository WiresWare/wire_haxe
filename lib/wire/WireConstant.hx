package wire;

/**
 * Shared error codes. The strings are kept identical to wire_dart / wire-ts
 * so diagnostics can be compared across the three implementations.
 */
class WireConstant {
    public static final ERROR__WIRE_ALREADY_REGISTERED:String = 'WR:1001 - Wire already registered, wireId: ';
    public static final ERROR__MIDDLEWARE_EXISTS:String = 'WR:2001 - Middleware already registered, middleware: ';
    public static final ERROR__LISTENER_IS_NULL:String = 'WR:3000 - Listener is null';
    public static final ERROR__DATA_IS_LOCKED:String = 'WR:3001 - WireData value change not allowed - data modification locked with token';
    public static final ERROR__DATA_IS_GETTER:String = 'WR:3003 - WireData is a getter - it cannot be modified only accessed';
    public static final ERROR__VALUE_IS_NOT_ALLOWED_TOGETHER_WITH_GETTER:String = 'WR:3004 - WireData is a getter - setting value together with getter is not allowed';
    public static final ERROR__SUBSCRIBE_TO_DATA_GETTER:String = 'WR:3005 - WireData is a getter - you can not subscribe/unsubscribe to getter, its locked hence setter is prohibited';
    public static final ERROR__ERROR_DURING_PROCESSING_SEND:String = 'WR:3006 - One of the listeners for the signal thrown an error';
    public static final ERROR__CANT_PUT_ALREADY_EXISTING_INSTANCE:String = 'WR:4001 - Cant put already existing instance (unlock first)';
    public static final ERROR__CANT_FIND_INSTANCE_NULL:String = 'WR:4002 - Cant find instance its not set';

    /** Used by the data-access mixin for a missing key. */
    public static inline function missingData(key:String):String {
        return 'Error: missing data on key - ' + key;
    }
}
