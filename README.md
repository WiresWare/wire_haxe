# Wire Haxe (experimental)

Communication and data-container layers for decoupled UI and business logic. This is the Haxe
implementation of the Wire library, brought to feature parity with `wire_dart` 1.7.0 and
`wire-ts` 1.4.0.

Wire is a small pub/sub "bus" plus an in-memory key/value container:

- **Communication layer** — string signals bound to handlers and scopes. `add`, `addMany`,
  `send`, `get`, `remove`, `detach`, `purge`.
- **Data-container layer** — `WireData` objects addressed by string key. `data`, `put`, `find`,
  subscriptions, locks, getters and reset/remove notifications.
- **Middleware** — observers of `onAdd`, `onSend`, `onRemove`, `onData`, `onDataError` and
  `onReset`.
- **Utilities** — data-access, database, command and readiness helpers.

## Install

```sh
haxelib install wire
```

Or use this checkout directly:

```sh
haxe -cp lib -main YourMain --interp
```

## Quick start

```haxe
import Wire;
import wire.WireListener;

class Example {
    static function main() {
        var scope = {};

        Wire.add(scope, 'GREET', function(payload:Dynamic, wireId:Int) {
            trace('Hello, ' + payload + ' (wire ' + wireId + ')');
            return payload;
        });

        var results = Wire.send('GREET', 'Haxe');
        trace(results.list); // ['Haxe']
        trace(results.signalHasNoSubscribers); // false

        Wire.data('counter', 1).subscribe(function(value:Dynamic) {
            trace('counter = ' + value);
        });
        Wire.data('counter', value -> value + 1); // notifies 2

        Wire.remove('GREET', scope);
    }
}
```

Register many handlers at once with a map:

```haxe
Wire.addMany(scope, [
    'START' => (payload, id) -> 'started',
    'STOP'  => (payload, id) -> 'stopped'
]);
```

## API

### `Wire` (static)

| Method | Description |
|---|---|
| `add(scope, signal, listener, replies = 0)` | Create a wire, notify `onAdd`, then attach it. `replies = 0` means unlimited. |
| `addMany(scope, map)` | Register every signal in a `Map<String, WireListener>`. |
| `attach(wire)` / `detach(wire)` | Add or remove a wire object. `detach` matches by signal and scope. |
| `has(?signal, ?wire)` | Check whether a signal or wire is registered. |
| `send(signal, payload = null, scope = null)` | Notify `onSend`, deliver to matching wires, return `WireSendResults`. |
| `remove(?signal, ?scope, ?listener)` | Remove matching wires. Precedence: signal, then scope, then listener. |
| `purge(withMiddleware = false)` | Clear wires, then data, then optionally middleware. Wire ids are never reset. |
| `get(?signal, ?scope, ?listener, ?wireId)` | Accumulate matches; criteria are concatenated, not deduplicated. |
| `getByWireId(wireId)` | Canonical lookup by wire id. |
| `middleware(value)` | Register middleware; duplicate instances throw `WR:2001`. |
| `data(key, ?value, ?getter)` | Get or create `WireData`. A function `value` receives the previous value. |
| `put(instance, ?lock)` | Store a locked instance under its runtime class name. |
| `find(classToken)` / `findByKey(key)` | Retrieve an instance; missing values throw `WR:4002`. |

### `WireData`

| Member | Description |
|---|---|
| `key`, `value` | Key and current value. `isSet` distinguishes "never set" from "cleared". |
| `isLocked`, `isGetter` | Lock/getter state. Getters are locked automatically. |
| `numberOfListeners`, `listenersExecutionMode` | Subscriber count and `SEQUENTIAL` / `PARALLEL` mode. |
| `lock(token)` / `unlock(token)` | Identity-token based write protection. |
| `subscribe(listener)` / `unsubscribe(?listener, immediate = false)` | Manage subscribers. Getter data rejects both. |
| `hasListener(listener)` | Whether a listener is subscribed. |
| `refresh()` | Notify subscribers with the stored value. |
| `refreshWith(value)` | Notify with an explicit value, including `null`. |
| `reset()` | Clear the value, notify `onReset`, and refresh subscribers. |
| `remove(clean = false)` | Clear lock/callbacks/listeners and drop the container from the store. |

Every value assignment triggers its own refresh, so rapid writes deliver every intermediate
value in order. Listeners are snapshotted before traversal; a listener removed during a refresh
is not invoked. A throwing listener is reported to `onDataError` and does not stop the others.

### Middleware

Extend `wire.WireMiddleware` and override the hooks you need:

```haxe
class Logger extends wire.WireMiddleware {
    override public function onData(key:String, prev:Dynamic, next:Dynamic):Void {
        trace(key + ': ' + prev + ' -> ' + next);
    }
    // onReset has a default fallback to onData(key, previous, null).
    // Override it with an empty body to silence reset notifications.
}
Wire.middleware(new Logger());
```

### Utilities

| Type | Purpose |
|---|---|
| `wire.WireDataAccess` | `has`, `hasNot`, `get`, `getMany`, `update`, `reset`, `remove`. |
| `wire.WireDatabaseService` | `init`, `exist`, `retrieve`, `save`, `delete` storage contract. |
| `wire.WireDatabaseMixin` | Service-backed persistence: primitives as strings, objects as JSON. |
| `wire.WireCommand` / `WireCommandWithData` / `WireCommandWithRequiredData` | Command helpers with `execute()` and `whenReady` / `requiredData`. |
| `wire.WireViewerMiddleware` | Debug middleware, in development. |

## Error codes

| Code | Meaning |
|---|---|
| `WR:1001` | Wire already registered with that id. |
| `WR:2001` | Middleware already registered. |
| `WR:3000` | Listener is null. |
| `WR:3001` | WireData is locked. |
| `WR:3003` | WireData is a getter. |
| `WR:3004` | Value supplied together with a getter. |
| `WR:3005` | Subscribe/unsubscribe attempted on a getter. |
| `WR:3006` | A listener threw while sending a signal (captured in `WireSendError`). |
| `WR:4001` | Instance already stored; unlock first. |
| `WR:4002` | Requested instance is not set. |

Missing keys in `WireDataAccess.get` throw `Error: missing data on key - <key>`.

## Differences from Dart / TypeScript

The behavior contract is shared, but Haxe idioms differ:

- **Synchronous API.** Haxe's standard library has no cross-target `Future`, so hooks and utilities
  return directly instead of promises/futures. The Dart async sequence maps to ordinary calls.
- **`find` takes a class token.** Haxe generics are erased at runtime; use `Wire.find(MyClass)` or
  `Wire.findByKey(key)` instead of Dart's `Wire.find<T>()`.
- **`refreshWith(null)`** is the explicit-null notification. Haxe cannot distinguish an omitted
  optional argument from an explicit `null`, so plain `refresh()` always uses the stored value.
- **Mixins are base classes.** `WireDataAccess`, `WireDatabaseMixin` and the command types are
  inherited; Haxe has no Dart-style mixins.
- **Middleware is a class.** Override hooks rather than implementing an interface; `onReset` is
  optional through inheritance.
- **`PARALLEL` mode** snapshots and notifies all subscribers in one turn, reporting every error
  after the traversal; Haxe has no structured concurrency in the standard library.
- **No generic payload filtering.** Haxe type parameters are erased, so every listener receives
  the payload regardless of its declared type.

## Build and test

```sh
# Compile the library for the configured targets (JS by default)
haxe builds/targets.hxml

# Run the test suite in the Haxe interpreter
haxe -cp lib -cp test -main Tests --interp

# Run the same suite as JavaScript
haxe -cp lib -cp test -main Tests -js bin/targets/tests.js -D js-es=6
node bin/targets/tests.js
```

The suite covers registration, results and errors, replies and the re-entrant-send race, purge,
data access, locks and getters, subscription/error handling, reset/remove notifications, and all
utility helpers.

## Publish

```sh
./submit.sh
```

## Related implementations

- [wire_dart](https://github.com/WiresWare/wire_dart)
- [wire_ts](https://github.com/WiresWare/wire_ts)
