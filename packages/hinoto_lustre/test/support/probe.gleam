//// Process count helpers for the Erlang tests.

@target(erlang)
@external(erlang, "probe", "process_count")
pub fn process_count() -> Int
