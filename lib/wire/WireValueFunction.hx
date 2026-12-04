package wire;

/** Value producer: receives the previous value and returns the next one. */
typedef WireValueFunction<T> = (prevValue:T) -> T;
