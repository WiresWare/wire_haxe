package wire;

/** Identity token controlling writes to a WireData instance. */
class WireDataLockToken {
    public function new() {}

    public function equal(token:WireDataLockToken):Bool {
        return this == token;
    }
}
