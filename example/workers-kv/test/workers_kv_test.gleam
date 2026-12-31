import gleeunit
import workers_kv

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn route_home_test() {
  assert workers_kv.route([]) == workers_kv.Home
}

pub fn route_keys_test() {
  assert workers_kv.route(["keys"]) == workers_kv.Keys
}

pub fn route_entry_test() {
  assert workers_kv.route(["greeting"]) == workers_kv.Entry("greeting")
}

pub fn route_not_found_test() {
  assert workers_kv.route(["a", "b"]) == workers_kv.NotFound
}
