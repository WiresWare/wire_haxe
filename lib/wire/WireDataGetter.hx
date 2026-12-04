package wire;

/** Lazily computed value for a WireData key. Getter data is always locked. */
typedef WireDataGetter<T> = (that:WireData<T>) -> T;
