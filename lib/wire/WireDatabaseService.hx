package wire;

/**
 * Storage contract equivalent to Dart's `WireDatabaseServiceAbstract`.
 * The Dart API is asynchronous; Haxe has no cross-target Future, so the Haxe
 * service is synchronous and uses the same method names and semantics.
 */
interface WireDatabaseService {
    function init(?key:String):Bool;
    function exist(key:String):Bool;
    function retrieve(key:String):Dynamic;
    function save(key:String, data:Dynamic):Void;
    function delete(key:String):Void;
}
