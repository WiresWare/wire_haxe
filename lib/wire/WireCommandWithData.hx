package wire;

/** Command with access to the Wire data container. */
class WireCommandWithData<T> extends WireCommand<T> {
    public function new() {
        super();
    }
}
