# Testing

The suite starts nothing: the library has no process. Tests are flat in `test/`, one file a topic, named after the module they test where there
is one (Credo's doctest check looks there). `test/fixtures/` tests the example modules of `test/support/fixtures/`, and `test/property/` holds
property tests with StreamData.

`test/support/` holds:

- `fixtures/`, `some_modules.ex`, `property_fixtures.ex`: guarded modules. `async_compile_sub_fields` and its like are compiled there, not in a test.
- `ash_test_setup.ex`, `ash_resources.ex`: an Ash domain and resources in memory (ETS), for both ways of a write: plain and atomic.
- `contract_fixtures.ex` and `gettext/`: a contract, its plugins and a German catalog.
- `validators.ex`: the functions the fixtures name.
- `mix/tasks/`: the Credence task of `mix ci`.

- How a test waits, stays async and is proved: the `mishka-code-design` skill, `references/testing.md`, and `docs/principles/testing.md`.
- `async: true` by default. A test is `async: false` only when it changes something every test sees, and the reason is written at
  the top of the module.
- No network: outside calls go through a stub or a stand-in; live tests are tagged and excluded without their key.
- Every mix task and installer is tested with `Igniter.Test`, including that a second run changes nothing (not done yet for ours: `TODO.md`).

## A feature comes with the tests that help build on it

A test here is not a check of one output after the fact. What a project writes against this library is a shape, a derive
extension or a contract; its `builder/1` and `GuardedStruct.Validate` are all a test of one needs, and `Module.example/0` gives a value to start from.
What needs more than that gets a case in `lib/` with one `use` line, as `use MishkaPay.ProviderCase` does.

- A public function is tested by what it answers for a good input, a wrong one and none, not by its inner calls.
- A macro or a DSL is tested in a module the test defines: what it makes, and the error a person sees when they write it wrong.
- An error is asserted by its kind and fields, never by its whole text.
- An optional dependency is tested both ways where it can be: with it, and without it.

## Speed

Run `mix test --slowest 10` on what the change touched. A test over about one second is investigated before the commit: a sleep,
a real call, `async: false` without need, a compile in the test. What made it slow, if it can come back, becomes a `FRICTION.md` row
and then a check.
