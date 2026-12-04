import Wire;
import wire.WireCommandWithRequiredData;
import wire.WireConstant;
import wire.WireData;
import wire.WireDataAccess;
import wire.WireDataLockToken;
import wire.WireDatabaseMixin;
import wire.WireDatabaseService;
import wire.WireException;
import wire.WireLayer;
import wire.WireListener;
import wire.WireMiddleware;
import wire.WireSendError;
import wire.WireDataListenersExecutionMode;

class TestFailure extends haxe.Exception {
    public function new(message:String) super(message);
}

typedef TestCase = {name:String, run:Void->Void};

/** Self-contained test harness: Haxe std has no cross-target test runner. */
class Tests {
    static var cases:Array<TestCase> = [];
    static var failures:Array<String> = [];
    static var passed:Int = 0;

    static function test(name:String, run:Void->Void):Void {
        cases.push({name: name, run: run});
    }

    static function eq(actual:Dynamic, expected:Dynamic, ?message:String):Void {
        if (actual != expected) {
            throw new TestFailure((message == null ? 'expected ' : message + ' expected ')
                + Std.string(expected) + ' but got ' + Std.string(actual));
        }
    }

    static function same(actual:Dynamic, expected:Dynamic, ?message:String):Void {
        if (actual != expected) throw new TestFailure(message == null ? 'identity mismatch' : message);
    }

    static function isTrue(value:Bool, ?message:String):Void {
        if (!value) throw new TestFailure(message == null ? 'expected true' : message);
    }

    static function isFalse(value:Bool, ?message:String):Void {
        if (value) throw new TestFailure(message == null ? 'expected false' : message);
    }

    static function expectThrows(run:Void->Void, ?expectedMessage:String):String {
        try {
            run();
        } catch (e:Dynamic) {
            var message = WireException.messageOf(e);
            if (expectedMessage != null && message.indexOf(expectedMessage) < 0) {
                throw new TestFailure('error "' + message + '" does not contain "' + expectedMessage + '"');
            }
            return message;
        }
        throw new TestFailure('expected an error');
    }

    static function reset():Void {
        Wire.purge(true);
    }

    static function main():Void {
        defineTests();
        for (testCase in cases) {
            try {
                reset();
                testCase.run();
                passed++;
            } catch (e:Dynamic) {
                failures.push(testCase.name + ': ' + WireException.messageOf(e));
            }
        }
        trace('Wire Haxe tests: ' + passed + '/' + cases.length + ' passed');
        for (failure in failures) trace('FAIL ' + failure);
        if (failures.length > 0) {
            #if sys
            Sys.exit(1);
            #else
            throw new TestFailure(failures.length + ' test(s) failed');
            #end
        }
    }

    static function defineTests():Void {
        // --- Registration and identity -------------------------------------
        test('1.1 add, has, detach and get by wire id', function() {
            var scope = {};
            var listener:WireListener = function(payload:Dynamic, id:Int) return null;
            var wire = Wire.add(scope, 'S1', listener);
            isTrue(Wire.has('S1'));
            isTrue(Wire.has(null, wire));
            isFalse(Wire.has('MISSING'));
            same(Wire.getByWireId(wire.id), wire);
            isTrue(Wire.detach(wire));
            isTrue(Wire.send('S1').signalHasNoSubscribers);
        });

        test('1.2 attach keeps an inert wire until attached', function() {
            var wire = new Wire({}, 'ATTACH', function(payload:Dynamic, id:Int) return null);
            isFalse(Wire.has(null, wire));
            Wire.attach(wire);
            isTrue(Wire.has(null, wire));
        });

        test('1.3 duplicate wire id is rejected', function() {
            var wire = new Wire({}, 'DUP', function(payload:Dynamic, id:Int) return null);
            Wire.attach(wire);
            expectThrows(function() Wire.attach(wire), WireConstant.ERROR__WIRE_ALREADY_REGISTERED);
        });

        test('1.4 duplicate middleware is rejected', function() {
            var middleware = new WireMiddleware();
            Wire.middleware(middleware);
            expectThrows(function() Wire.middleware(middleware), WireConstant.ERROR__MIDDLEWARE_EXISTS);
        });

        test('1.5 addMany registers every signal', function() {
            var scope = {};
            var wires = Wire.addMany(scope, [
                'A' => function(p:Dynamic, id:Int) return 'a',
                'B' => function(p:Dynamic, id:Int) return 'b'
            ]);
            eq(wires.length, 2);
            eq(Wire.send('A').list[0], 'a');
            eq(Wire.send('B').list[0], 'b');
            isTrue(Wire.remove('A', scope));
        });

        test('1.6 get combines criteria without deduplication', function() {
            var scope = {};
            Wire.add(scope, 'LOOKUP', function(p:Dynamic, id:Int) return null);
            eq(Wire.get('LOOKUP', scope).length, 2);
            eq(Wire.get(null, scope).length, 1);
        });

        test('1.7 remove by scope and listener', function() {
            var scopeA = {};
            var scopeB = {};
            var listener:WireListener = function(p:Dynamic, id:Int) return null;
            Wire.add(scopeA, 'R', listener);
            Wire.add(scopeB, 'R', listener);
            isTrue(Wire.remove('R', scopeA));
            isFalse(Wire.remove('R', scopeA));
            eq(Wire.get('R').length, 1);
            isTrue(Wire.remove(null, null, listener));
            eq(Wire.get('R').length, 0);
        });

        // --- Sending, results and replies ----------------------------------
        test('2.1 send collects non-null results, middleware sees scope', function() {
            var scope = {};
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            Wire.add(scope, 'SEND', function(p:Dynamic, id:Int) return p);
            Wire.add({}, 'SEND', function(p:Dynamic, id:Int) return null);
            var results = Wire.send('SEND', 'payload', scope);
            eq(results.list.length, 1);
            eq(results.list[0], 'payload');
            isFalse(results.signalHasNoSubscribers);
            same(middleware.sendScopes[0], scope);
        });

        test('2.2 unregistered signal has no subscribers', function() {
            var results = Wire.send('NOPE');
            isTrue(results.signalHasNoSubscribers);
            eq(results.list.length, 0);
        });

        test('2.3 replies are exhausted before the listener runs', function() {
            var scope = {};
            var calls = 0;
            var recursiveNoSubscribers = false;
            var wire = Wire.add(scope, 'ONCE', function(p:Dynamic, id:Int) {
                calls++;
                recursiveNoSubscribers = Wire.send('ONCE').signalHasNoSubscribers;
                return null;
            }, 1);
            Wire.send('ONCE');
            eq(calls, 1);
            isTrue(recursiveNoSubscribers);
            eq(Wire.get('ONCE').length, 0);
            eq(wire.listener, null);
        });

        test('2.4 a throwing listener is captured, not propagated', function() {
            Wire.add({}, 'ERR', function(p:Dynamic, id:Int) return 1);
            Wire.add({}, 'ERR', function(p:Dynamic, id:Int) {
                throw new WireException('first');
                return null;
            });
            Wire.add({}, 'ERR', function(p:Dynamic, id:Int) {
                throw new WireException('second');
                return null;
            });
            var results = Wire.send('ERR');
            isTrue(results.hasError);
            eq(results.errors.length, 2);
            // Non-error results plus the two captured WireSendErrors.
            eq(results.list.length, 3);
            eq(results.list[0], 1);
            isTrue(results.errorsString.indexOf('first') >= 0);
            isTrue(results.errorsString.indexOf('second') >= 0);
            isTrue(results.errorsString.indexOf(WireConstant.ERROR__ERROR_DURING_PROCESSING_SEND) >= 0);
        });

        test('2.5 purge clears wires, data and optionally middleware', function() {
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            Wire.add({}, 'PURGE', function(p:Dynamic, id:Int) return null);
            Wire.data('PURGE_DATA', 'value');
            Wire.purge(true);
            isTrue(Wire.send('PURGE').signalHasNoSubscribers);
            isFalse(Wire.data('PURGE_DATA').isSet);
            Wire.add({}, 'PURGE2', function(p:Dynamic, id:Int) return null);
            Wire.send('PURGE2');
            eq(middleware.sendCount, 0);
        });

        // --- WireData ------------------------------------------------------
        test('3.1 data is always available; null value is a no-op', function() {
            var data = Wire.data('KEY');
            isFalse(data.isSet);
            same(data, Wire.data('KEY'));
            Wire.data('KEY', null);
            isFalse(data.isSet);
            Wire.data('KEY', 'value');
            isTrue(data.isSet);
            eq(data.value, 'value');
            isFalse(data.isLocked);
        });

        test('3.2 value producer receives the previous value', function() {
            Wire.data('INC', 1);
            Wire.data('INC', function(previous:Dynamic) return previous + 1);
            eq(Wire.data('INC').value, 2);
        });

        test('3.3 intermediate values are delivered in order', function() {
            var received:Array<Dynamic> = [];
            Wire.data('MID').subscribe(function(value:Dynamic) received.push(value));
            Wire.data('MID', 1);
            Wire.data('MID', 'two');
            Wire.data('MID', [3]);
            eq(received.length, 3);
            eq(received[0], 1);
            eq(received[1], 'two');
            eq(received[2][0], 3);
        });

        test('3.4 refreshWith(null) notifies null; refresh uses stored value', function() {
            var received:Array<Dynamic> = [];
            Wire.data('NULLABLE', 'stored').subscribe(function(value:Dynamic) received.push(value));
            Wire.data('NULLABLE').refresh();
            Wire.data('NULLABLE').refreshWith(null);
            eq(received[0], 'stored');
            eq(received[1], null);
        });

        test('3.5 unsubscribe removes one or all listeners', function() {
            var first = 0;
            var second = 0;
            var listenerA = function(value:Dynamic) first++;
            var listenerB = function(value:Dynamic) second++;
            var data = Wire.data('SUBS');
            data.subscribe(listenerA).subscribe(listenerB);
            eq(data.numberOfListeners, 2);
            data.refresh();
            data.unsubscribe(listenerA);
            data.refresh();
            eq(first, 1);
            eq(second, 2);
            data.unsubscribe();
            eq(data.numberOfListeners, 0);
        });

        test('3.6 a listener unsubscribed mid-refresh is skipped', function() {
            var calls = 0;
            var data = Wire.data('MID_UNSUB');
            var second:Dynamic->Void = null;
            var first = function(value:Dynamic) {
                calls++;
                data.unsubscribe(second);
            };
            second = function(value:Dynamic) {
                calls++;
            };
            data.subscribe(first).subscribe(second);
            data.refresh();
            eq(calls, 1);
            isFalse(data.hasListener(second));
        });

        test('3.7 listener errors are reported and the chain continues', function() {
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            var lastCall = 0;
            var data = Wire.data('ERR_DATA');
            data.subscribe(function(v:Dynamic) throw new WireException('first error'));
            data.subscribe(function(v:Dynamic) throw new WireException('second error'));
            data.subscribe(function(v:Dynamic) lastCall++);
            data.refresh();
            eq(lastCall, 1);
            eq(middleware.dataErrors.length, 2);
        });

        test('3.8 PARALLEL mode reports every listener error', function() {
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            var data = Wire.data('PAR_DATA');
            data.listenersExecutionMode = PARALLEL;
            data.subscribe(function(v:Dynamic) throw new WireException('p1'));
            data.subscribe(function(v:Dynamic) throw new WireException('p2'));
            data.subscribe(function(v:Dynamic) {});
            data.refresh();
            eq(middleware.dataErrors.length, 2);
            eq(data.listenersExecutionMode, PARALLEL);
        });

        test('3.9 reset notifies middleware and clears the value', function() {
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            var received:Array<Dynamic> = [];
            Wire.data('RESET', 'value').subscribe(function(v:Dynamic) received.push(v));
            Wire.data('RESET').reset();
            isFalse(Wire.data('RESET').isSet);
            eq(middleware.resetCount, 1);
            eq(received[received.length - 1], null);
        });

        test('3.10 reset falls back to onData when onReset is not overridden', function() {
            var middleware = new FallbackMiddleware();
            Wire.middleware(middleware);
            Wire.data('NO_RESET', 'value');
            middleware.calls = [];
            Wire.data('NO_RESET').reset();
            eq(middleware.calls.length, 1);
            eq(middleware.calls[0], 'onData:NO_RESET:value:null');
        });

        test('3.11 remove drops the container from the store', function() {
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            var data = Wire.data('REMOVE_ME', 'value');
            data.remove();
            isFalse(data.isSet);
            eq(data.numberOfListeners, 0);
            eq(middleware.removedKeys.length, 1);
            eq(middleware.removedKeys[0], 'REMOVE_ME');
        });

        // --- Locks and getters ---------------------------------------------
        test('4.1 lock and unlock use token identity', function() {
            var token = new WireDataLockToken();
            var other = new WireDataLockToken();
            var data = Wire.data('LOCK', 'initial');
            isTrue(data.lock(token));
            isTrue(data.isLocked);
            expectThrows(function() Wire.data('LOCK', 'changed'), WireConstant.ERROR__DATA_IS_LOCKED);
            isTrue(data.unlock(token));
            isFalse(data.isLocked);
            Wire.data('LOCK', 'changed');
            eq(data.value, 'changed');
            isTrue(data.lock(token));
            isTrue(data.lock(token));
            isFalse(data.lock(other));
        });

        test('5.1 getter data is locked and rejects writes and subscribers', function() {
            Wire.data('USER', {name: 'Wire'});
            var getter = function(that:WireData<Dynamic>) return Wire.data('USER').value.name + '!';
            var data = Wire.data('GETTER', null, getter);
            isTrue(data.isGetter);
            isTrue(data.isLocked);
            eq(data.value, 'Wire!');
            expectThrows(function() data.subscribe(function(v:Dynamic) {}), WireConstant.ERROR__SUBSCRIBE_TO_DATA_GETTER);
            expectThrows(function() Wire.data('GETTER', 'value'), WireConstant.ERROR__VALUE_IS_NOT_ALLOWED_TOGETHER_WITH_GETTER);
        });

        // --- Utilities -----------------------------------------------------
        test('6.1 data access get and getMany', function() {
            var access = new WireDataAccess();
            isTrue(access.hasNot('ABSENT'));
            expectThrows(function() access.get('ABSENT'), 'Error: missing data on key - ABSENT');
            Wire.data('A', 1);
            Wire.data('B', 2);
            var map = access.getMany(['A', 'B']);
            eq(map.get('A'), 1);
            eq(map.get('B'), 2);
            isFalse(access.hasNot('A'));
        });

        test('6.2 update writes or refreshes with null', function() {
            var access = new WireDataAccess();
            var received:Array<Dynamic> = [];
            Wire.data('UPDATE').subscribe(function(v:Dynamic) received.push(v));
            access.update('UPDATE', 10);
            access.update('UPDATE');
            eq(received[0], 10);
            eq(received[1], null);
            access.reset('UPDATE');
            isFalse(access.has('UPDATE'));
            access.remove('UPDATE');
        });

        test('6.3 database service and mixin persist JSON values', function() {
            var db = new MemoryDatabase();
            isFalse(db.exist('key'));
            db.save('key', 'value');
            isTrue(db.exist('key'));
            eq(db.retrieve('key'), 'value');
            db.delete('key');
            isFalse(db.exist('key'));
            var mixin = new WireDatabaseMixin(db);
            mixin.persist('object', {a: 1});
            eq(mixin.retrieve('object'), '{"a":1}');
            mixin.persist('number', 5);
            eq(mixin.retrieve('number'), '5');
            mixin.delete('object');
            eq(mixin.retrieve('object'), null);
            mixin.delete('absent');
            mixin.persist('object', null);
            eq(mixin.retrieve('object'), null);
        });

        test('6.4 required-data command readiness', function() {
            Wire.data('READY', 7);
            var ready = new WireCommandWithRequiredData<Int>(['READY']);
            isTrue(ready.whenReady);
            eq(ready.requiredData.get('READY'), 7);
            var missing = new WireCommandWithRequiredData<Int>(['ABSENT_READY']);
            isFalse(missing.whenReady);
            expectThrows(function() missing.requiredData, 'Error: missing data on key - ABSENT_READY');
        });

        test('7.1 middleware onAdd fires before attach', function() {
            var middleware = new RecordingMiddleware();
            Wire.middleware(middleware);
            Wire.add({}, 'ADD_ORDER', function(p:Dynamic, id:Int) return null);
            eq(middleware.events[0], 'onAdd');
        });
    }
}

class RecordingMiddleware extends WireMiddleware {
    public var events:Array<String> = [];
    public var sendScopes:Array<Dynamic> = [];
    public var removedKeys:Array<String> = [];
    public var dataErrors:Array<Dynamic> = [];
    public var resetCount:Int = 0;
    public var sendCount:Int = 0;

    override public function onAdd(wire:Wire):Void events.push('onAdd');

    override public function onSend(signal:String, payload:Dynamic, scope:Dynamic):Void {
        events.push('onSend');
        sendScopes.push(scope);
        sendCount++;
    }

    override public function onRemove(signal:String, scope:Dynamic, listener:Dynamic):Void {
        events.push('onRemove');
    }

    override public function onData(key:String, prevValue:Dynamic, nextValue:Dynamic):Void {
        events.push('onData');
        if (nextValue == null) {
            if (removedKeys.indexOf(key) < 0) removedKeys.push(key);
        }
    }

    override public function onDataError(error:Dynamic, key:String, value:Dynamic):Void {
        dataErrors.push(WireException.messageOf(error));
    }

    override public function onReset(key:String, prevValue:Dynamic):Void {
        resetCount++;
        if (removedKeys.indexOf(key) < 0) removedKeys.push(key);
    }
}

/** Middleware that does not override onReset: default fallback must be safe. */
class FallbackMiddleware extends WireMiddleware {
    public var calls:Array<String> = [];

    override public function onData(key:String, prevValue:Dynamic, nextValue:Dynamic):Void {
        calls.push('onData:' + key + ':' + Std.string(prevValue) + ':' + Std.string(nextValue));
    }
}

class MemoryDatabase implements WireDatabaseService {
    var map:Map<String, Dynamic> = new Map<String, Dynamic>();

    public function new() {}

    public function init(?key:String):Bool return true;
    public function exist(key:String):Bool return map.exists(key);
    public function retrieve(key:String):Dynamic return map.get(key);
    public function save(key:String, data:Dynamic):Void map.set(key, data);
    public function delete(key:String):Void map.remove(key);
}
