# SephiaCredo

[![Hex.pm](https://img.shields.io/hexpm/v/sephia_credo.svg)](https://hex.pm/packages/sephia_credo)
[![HexDocs](https://img.shields.io/badge/hex-docs-blue.svg)](https://hexdocs.pm/sephia_credo)
[![License: MIT](https://img.shields.io/badge/license-MIT-brightgreen.svg)](https://opensource.org/licenses/MIT)

[Credo](https://github.com/rrrene/credo) checks for common Elixir pitfalls.

SephiaCredo catches performance anti-patterns, incorrect operator usage, and dead code in your test setups — issues that the compiler and standard Credo rules miss.

## Installation

SephiaCredo requires [Credo](https://hexdocs.pm/credo) to already be installed in your project.

### With Igniter (recommended)

If your project uses [Igniter](https://hexdocs.pm/igniter), a single command will add the dependency and register all checks in your `.credo.exs`:

```bash
mix igniter.install sephia_credo --only dev,test
```

### Manual

Add `sephia_credo` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:sephia_credo, "~> 0.11", only: [:dev, :test], runtime: false}
  ]
end
```

Then fetch the dependency and add the checks to the `extra` section of your `.credo.exs`:

```bash
mix deps.get
```

```elixir
# .credo.exs
%{
  configs: [
    %{
      name: "default",
      checks: %{
        extra: [
          {SephiaCredo.Checks.AppendInLoop, []},
          {SephiaCredo.Checks.AshCodeInterfaceReadWithArgs, []},
          {SephiaCredo.Checks.AssertWithoutAssertion, []},
          {SephiaCredo.Checks.ChangelogInDoc, []},
          {SephiaCredo.Checks.DisproportionateModuleDoc, []},
          {SephiaCredo.Checks.EnumAtInLoop, []},
          {SephiaCredo.Checks.KeywordBagParameter, []},
          {SephiaCredo.Checks.MapAsSet, []},
          {SephiaCredo.Checks.MultiStepMutationWithoutTransaction, []},
          {SephiaCredo.Checks.PatternMatchInFunctionHead, []},
          {SephiaCredo.Checks.PreloadInLoop, []},
          {SephiaCredo.Checks.ProcessSleepInTests, []},
          {SephiaCredo.Checks.ProjectImport, allowed: ["MyAppWeb.CoreComponents"]},
          {SephiaCredo.Checks.RawRuntimeError, []},
          {SephiaCredo.Checks.RepoInAshResource, []},
          {SephiaCredo.Checks.ShadowedAlias, []},
          {SephiaCredo.Checks.StructComparisonOperator, []},
          {SephiaCredo.Checks.TrivialWrapperFunction, []},
          {SephiaCredo.Checks.UndefinedDocReference, []},
          {SephiaCredo.Checks.UnusedSetupKeysInTests, []},
          {SephiaCredo.Checks.UnusedSetupKeysPerTest, []},
          {SephiaCredo.Checks.UtcCalendarDate, local_date_call: "LocalTime.today()"}
          # Opt-in, see "Opt-in checks" below:
          # {SephiaCredo.Checks.SysGetStateWithoutTimeoutInPoll, []},
          # Layout: they encode a folder convention.
          # {SephiaCredo.Checks.ModuleLayout, included_paths: ["lib/my_app/"]},
          # {SephiaCredo.Checks.TestLayout, []},
          # {SephiaCredo.Checks.UniqueModuleName, included_paths: ["lib/my_app/"]},
          # Query cost: run Credo after `mix compile`.
          # {SephiaCredo.Checks.AshActionInLoop, []},
          # {SephiaCredo.Checks.DeepLoad, max_relationships: 4},
          # {SephiaCredo.Checks.MissingAtomicCallback, []},
          # {SephiaCredo.Checks.QueryWithoutBatchCallback, []},
          # {SephiaCredo.Checks.RollbackOnSuccess, []},
          # {SephiaCredo.Checks.UnneededRequireAtomicFalse, []}
        ]
      }
    }
  ]
}
```

The installer adds only the checks enabled by default. The [changelog](CHANGELOG.md) lists what changes between releases, including the config changes an upgrade needs.

## Checks

Checks marked *opt-in* are not in the generated config. Each has its own section below: [opt-in checks](#opt-in-checks), [layout checks](#layout-checks-opt-in) and [query cost checks](#query-cost-checks-opt-in).

| Check | Category | Description |
|---|---|---|
| `AppendInLoop` | Refactor | Flags O(n²) `++` inside loops (`reduce`, `fold`, `for/reduce`, recursive functions) |
| `AshActionInLoop` | Warning *(opt-in)* | Flags a database call that runs once per element of a loop, directly or through the module's own functions |
| `AshCodeInterfaceReadWithArgs` | Warning | Flags `define :name, action: :read, args: [...]` inside `code_interface` — Ash's generic `:read` action raises at runtime when called with args |
| `AssertWithoutAssertion` | Warning | Flags `assert pattern = expr` in tests where the bound variables are never used — the match succeeds vacuously |
| `ChangelogInDoc` | Readability | Flags a doc attribute narrating the code's own history — what it used to do, which alternative was rejected, which incident prompted the fix |
| `DeepLoad` | Refactor *(opt-in)* | Flags a load naming more than `max_relationships` relationships, each its own query |
| `DisproportionateModuleDoc` | Readability | Flags a `@moduledoc` large relative to its module — prose carrying a rule, a contract or a data set the code should carry |
| `EnumAtInLoop` | Refactor | Flags `Enum.at` with a computed or negative index inside a loop — O(n) per element, so O(n²) overall |
| `KeywordBagParameter` | Refactor | Flags a parameter the body only reaches into with `Keyword.get/fetch/take` — a parameter list in disguise |
| `MapAsSet` | Refactor | Flags membership testing against `Map.keys/1` — allocates and scans where `Map.has_key?/2` is O(1) |
| `ModuleLayout` | Design *(opt-in)* | Flags a module under `included_paths` whose file path does not spell its name |
| `MissingAtomicCallback` | Warning *(opt-in)* | Flags a change or validation an update or destroy runs that has no `atomic/3`: make it atomic, or say why it cannot be |
| `MultiStepMutationWithoutTransaction` | Warning | Flags a function performing 2+ database mutations outside a transaction — a mid-sequence failure leaves partial state |
| `PatternMatchInFunctionHead` | Refactor | Flags a single-clause function whose whole body is a `case` on one of its own parameters |
| `PreloadInLoop` | Warning | Flags `Repo.preload` / `Ash.load` inside `Enum.*`, `Stream.*`, `Task.async_stream` or `for` — one query per element (N+1) |
| `ProcessSleepInTests` | Refactor | Flags `Process.sleep` in `*_test.exs` files — causes flakes and slows the suite |
| `ProjectImport` | Design | Flags `import` of the project's own modules — callers stop being searchable and the importer becomes a compile-time dependent |
| `QueryWithoutBatchCallback` | Warning *(opt-in)* | Flags a validation, change or notifier that queries per record in a bulk action because it lacks the batch callback |
| `RawRuntimeError` | Warning | Flags `raise "msg"` and `raise RuntimeError, ...` — error trackers can't group these meaningfully |
| `RepoInAshResource` | Warning | Flags a statement-executing `Repo` call inside an Ash resource, change, validation, calculation or preparation — no tenant scoping, no notifications, no authorization |
| `RollbackOnSuccess` | Warning *(opt-in)* | Flags a transaction that rolls back on its `{:ok, _}` path: a preview that does all the work |
| `ShadowedAlias` | Warning | Flags two aliases in one scope sharing a final segment — every call resolves to the second and the first is unreachable, with no compiler warning |
| `StructComparisonOperator` | Warning | Forbids `<`/`>`/`<=`/`>=`/`==`/`!=` on `Date`/`Time`/`DateTime`/`NaiveDateTime`/`Decimal`/`Version` — use `*.compare/2` instead — and `Enum.min/max/min_max/sort`, their `_by` variants or `min/max` on them without a sorter — pass the module |
| `SysGetStateWithoutTimeoutInPoll` | Warning *(opt-in)* | Flags `:sys.get_state/1` inside a polling fn without surrounding `try/catch :exit` — flakes under load |
| `TestLayout` | Design *(opt-in)* | Flags a `<Module>Test` whose file does not mirror `<Module>`'s file under `test/`, and any other test module whose name does not spell its path |
| `TrivialWrapperFunction` | Refactor | Flags a single-clause `defp` that only forwards its arguments to another module |
| `UndefinedDocReference` | Warning | Flags a backticked module reference — in a doc, a `description:` or a `raise` message — that names no module in the project or its dependencies |
| `UniqueModuleName` | Design *(opt-in)* | Flags two modules under `included_paths` ending in the same name — their aliases silently shadow each other |
| `UnneededRequireAtomicFalse` | Warning *(opt-in)* | Flags `require_atomic? false` on an update or destroy that Ash builds atomically |
| `UnusedSetupKeysInTests` | Design | Flags `setup` fixture work no test in scope reads — the unused-variable warning the compiler can't give you |
| `UnusedSetupKeysPerTest` | Design | Flags a test that consumes none of the setup keys in scope for it |
| `UtcCalendarDate` | Warning | Flags a calendar date taken from the UTC clock — `Date.utc_today()`, or `utc_now()` collapsed with `to_date/1` — which is the previous day's date for the first hours of every local day |

### AppendInLoop

Appending to a list with `++` inside a loop (`Enum.reduce`, `Enum.flat_map_reduce`, `for/reduce`, or a recursive function) creates a new copy of the left-hand list on every iteration, turning an O(n) traversal into O(n²). This check flags those call sites and suggests prepending with `[head | acc]` and reversing at the end, or collecting into a different data structure.

Only the accumulator on the **left** is flagged — that is the list that grows. `item ++ acc` copies the bounded left side and is the idiomatic way to prepend a list, so it is left alone, as is `[item] ++ list` and a loop-invariant list built for a call. `acc ++ f(acc)` is left alone too: feeding the accumulator back in means each step needs it in order, so prepend-and-reverse is not available. Inside a capture, `&1` counts as the accumulator only when the capture is handed to a call that also receives the accumulator — `Map.update(acc, key, [item], &(&1 ++ [item]))` grows the list stored under `key`. A capture the accumulator never reaches, such as `Enum.map(group, &(&1 ++ [:tag]))`, appends to a bounded element and is left alone.

### AshCodeInterfaceReadWithArgs

Inside an Ash `code_interface do ... end` block, `define :name, action: :read, args: [...]` registers a code interface against Ash's generic `:read` action, which declares no inputs. Calling the resulting function raises `Ash.Error.Invalid.NoSuchInput` at runtime. The bug typically ships silently — LiveView callers wrap the call in `else {:error, _} -> ...` and the page just "doesn't do anything." Define a custom read action that declares the args, or remove `args:`.

### AssertWithoutAssertion

`assert x = expr` (or any pattern with fresh bindings on the left) succeeds vacuously: the pattern always matches a bare variable, so the assertion tests nothing about `expr`. If the bound variables are never referenced afterward, the assertion is dead. Reference them in subsequent assertions, or use `assert match?(pattern, expr)`. Test files only (`*_test.exs`).

### ChangelogInDoc

A `@moduledoc`, `@doc`, `@typedoc` or `@shortdoc` that narrates the code's own history — what the module used to do, which alternative was rejected, which incident prompted a fix. That history is worth recording, but a pull request dates and attributes it and a doc does neither; it just leaves every future reader a paragraph to skip about a shape they never saw. The note also outlives the rename that invalidates it, and it copies: on one 1420-module project the same sentence about a form that "used to carry two mutually exclusive booleans" sits verbatim in two sibling modules.

`used to` is matched as past habitual only, because the passive participle is the far more common reading in real docs and means nothing of the sort:

```elixir
# reported — narrates a past shape
@moduledoc "Rung 3 used to be a `Parcels` load bearer whose type measured 1x1x1 cm."

# not reported — describes what is
@moduledoc "Boundaries used to classify severity levels."
@moduledoc "These credentials are never used to log in."
```

A copula, `never`, `not`, or a sentence boundary before the phrase marks the passive reading. A bare subject does not, so `the form used to carry` is reported and `a key used to decide` is too — the two are grammatically identical and no pattern separates them. On the same project that restriction takes the check from 34 reports, roughly two thirds of them passive, to 13 of which ten are genuine.

Terms that double as domain vocabulary are deliberately out of the defaults. `leftover` reads as history in `the name is a leftover` and as a record type in `returned in :leftover as %Leftover{} values`; all four of its matches on that project were the record. `indicators` takes plain strings or regexes and replaces the default list:

```elixir
{SephiaCredo.Checks.ChangelogInDoc, indicators: ["used to", "previously", "originally"]}
```

Narrative with no marker phrase — an incident retold in the past tense, an alternative weighed in the present — reads as ordinary prose and still needs a human.

### DisproportionateModuleDoc

A `@moduledoc` that outweighs its module is documenting something the code should have carried. Absolute length measures nothing — a 700-line LiveView with a six-line moduledoc is fine, and the same six lines over a 20-line helper are the whole file. The ratio is what finds small modules, and that is where the problem concentrates: a one-function module is the easiest place to park a design note with nowhere else to live.

```elixir
defmodule Oban.SnoozePolicy do
  @moduledoc """
  Shared ceiling for Oban jobs that answer transient failures with `{:snooze, _}`.

  Oban increments `job.max_attempts` on every snooze, so `attempt < max_attempts`
  stays true forever and a job that keeps snoozing retries without bound.

  Callers that hand the result straight back to Oban must convert exhaustion into
  `{:cancel, _}` rather than re-raising: the earlier snoozes already inflated
  `max_attempts`, so a re-raised exception still satisfies Oban's own check.
  """

  @max_attempts 5

  def should_snooze?(%Oban.Job{attempt: attempt}), do: attempt < @max_attempts
end
```

Fourteen lines of doc over one line of code, and the second paragraph is a contract every caller must honour that nothing enforces — which is the tell. A rule worth writing down belongs in a function that applies it, here one returning `{:cancel, reason}` rather than a boolean and a paragraph about what to do with it. Moving the prose into the functions' `@doc`s is not that: it clears the report and leaves the rule exactly as unenforced.

Two further shapes it finds: prose restating data that lives elsewhere (a trusted-proxy set spelled out in a doc while the code reads it from config, the two free to drift), and a design note about a *different* system parked in whichever module felt topical — solver semantics, wire formats, a dependency's behaviour — documenting nothing the file contains.

`min_doc_lines` (default `10`) is the floor below which a moduledoc is never reported, however small its module; `max_ratio` (default `0.15`) is the fraction of the module's lines above which it is. Expect a substantial first reading on an existing codebase: on one 1420-module project, 173 modules at the defaults and 32 at `min_doc_lines: 12, max_ratio: 0.35`. In `credo diff` that backlog costs nothing, so the defaults are set where they catch new prose rather than where they keep the first run quiet.

Docs that are load-bearing for *this* code — a unit convention, an ordering constraint, a footgun with no other home — are the case for `# credo:disable-for-next-line`.

### EnumAtInLoop

`Enum.at(list, i)` walks the enumerable to reach index `i`. Called once per element of another collection, that turns an O(n) traversal into O(n²) — the same class of bug as `AppendInLoop`. Fix by indexing the collection once into a map, or by iterating both collections together with `Enum.zip/2` and dropping the index entirely.

A non-negative integer-literal index is not flagged: `Enum.at(list, 3)` takes at most four steps, bounded by the literal rather than by the length of the list. A negative literal *is* flagged — reaching `-1` means walking to the end, so it costs O(n) like any computed index. The fix is to take the element once before the loop; swapping in `List.last/1` is the same walk and changes nothing. As with `PreloadInLoop`, only per-element regions are examined, so `Enum.at` in the collection a loop iterates over is not reported.

Known limitation: the check cannot know how large a collection is, so `Enum.at` over a three-element list inside a loop is reported the same as a walk over a large matrix. Both are O(n²); only one is worth your time.

Test code is not checked: `*_test.exs` files and anything under `test/` that is not under `lib/`, such as `test/support`. A test walks a fixture of a few rows, where the quadratic cost never shows. `include_tests: true` checks it too.

### KeywordBagParameter

A parameter the body only reaches into with `Keyword.get/fetch/fetch!/take/has_key?` is a parameter list wearing a disguise — it hides the real signature from the caller, from the compiler, and from pattern matching. The check reports the keys it found, so the message names the signature to write:

> `create_order` reads `:customer`, `:address`, `:priority` out of `opts` — name them: `create_order(customer, address, priority)`

Detection is by **shape, not by parameter name**, so renaming `opts` to `options` changes nothing. A keyword list that is only forwarded (`def all(query, opts), do: Repo.all(query, opts)`) reads no keys and is never reported. Neither is one the body reads keys off *and* passes on whole — the callee still wants the list, so the signature in the message would not compile — nor a callback marked `@impl`, whose arity belongs to the behaviour rather than to you.

`min_keys` (default `3`) sets how many distinct keys make a bag. `ignored_keys` lists keys conventionally forwarded rather than turned into parameters — `:actor`, `:authorize?`, `:tenant`, `:domain`, `:context`, `:timeout`, `:tracer` by default. This is the most opinionated check in the set; `min_keys` is the dial.

### MapAsSet

`Enum.member?(Map.keys(map), key)` builds the entire key list and scans it linearly, where the map answers the same question in O(1). The pipe form and `key in Map.keys(map)` are the same AST — `in` on a non-literal right side compiles to `Enum.member?/2`. All three become `Map.has_key?(map, key)`.

Only `Map.keys/1` is flagged. `Map.values/1` has no constant-time membership equivalent, so reporting it would be a complaint with no fix.

### MultiStepMutationWithoutTransaction

A function that performs two or more database mutations without wrapping them in `Repo.transaction/1`, `Ash.transaction/2`, or an `Ecto.Multi` leaves the database in a partial state if one of them fails. Counts `Repo.*` writes (any alias ending in `Repo`), direct `Ash.*` mutations, and — when you list resource modules in `ash_resources:` — Ash code-interface calls on them. Local helpers that mutate are followed, so dispatching the writes into private functions doesn't hide them.

Mutually exclusive paths are not summed: a `case`, `cond`, `if`/`else`, `with`/`else`, `fn` with multiple clauses, or a `try`'s handler contributes its *worst* branch, not the total across branches. So a `case` that dispatches to a different single-write helper per branch is not a finding, and neither is `try do work() rescue _ -> record_failure() end` — the handler compensates for the body rather than continuing it. A function-level `rescue`/`catch`/`else`/`after` reads exactly like the `try` it lowers to, so the handlers are alternatives to the body and `after` counts on top of it.

Mutations are counted per call site, so a single write inside a loop (`Enum.each(items, &Repo.delete/1)`) counts as one and is not reported on its own.

Test files are skipped: ExUnit's SQL sandbox wraps each test in a transaction and rolls it back, so the failure mode can't occur there. Use `excluded_functions:` for anything else you want quiet — progress or telemetry writes that are deliberately committed ahead of the work they describe are the common case.

### PatternMatchInFunctionHead

A single-clause function whose entire body is a `case` on one of its own parameters is multiple function clauses written the long way. Move the patterns into the head, where the compiler checks them and the reader sees the shapes up front.

Only the unambiguous shape is reported: one clause, no guard on the head, and the whole body is a `case` on a *bare parameter* with more than one branch. A `case` on anything computed, one that is part of a larger body, or one whose function also carries a `rescue`/`catch`/`else`/`after` clause — which has nowhere to go once the body is split across heads — stays put.

### PreloadInLoop

`Repo.preload` or `Ash.load` inside `Enum.*`/`Stream.*` iteration, `Task.async_stream`, or a `for` comprehension runs one query per element — the textbook N+1. Load the collection in one call instead: `Repo.preload(users, :posts)`, `Ash.load(records, :items)`; both accept a list and batch the queries.

Only the parts of a loop that run per element are examined — the lambda handed to an iterating call, and a comprehension's body and filters. The collection being iterated is evaluated once, so the batched form this check asks for (`Enum.map(Repo.preload(users, :posts), &...)`) is not itself reported.

Test code is not checked: `*_test.exs` files and anything under `test/` that is not under `lib/`, such as `test/support`. A test's loop runs over a handful of fixture rows, so a load per element costs nothing worth saving. `include_tests: true` checks it too.

### ProcessSleepInTests

`Process.sleep/1` in test bodies, `setup` blocks, or `setup_all` blocks causes timing-dependent flakes and slows the suite linearly. Prefer `assert_receive`, `assert_eventually`, or a polling helper. Test files only (`*_test.exs`).

A sleep inside a bounded retry helper is exempt — a `def`/`defp` that calls itself with one argument decremented by a literal is the polling helper this check asks for, and its sleep is the backoff between attempts, not a guess at how long the work takes.

### ProjectImport

An imported function is called without its module, so a search for the module misses its callers and a dead function hides behind the import. The import also makes the importer a compile-time dependent of the imported module, widening what an edit recompiles; an alias does not. Function components follow the same rule: `<ListRoutesHelpers.stop_row />` works as well as `<.stop_row />`.

The project's modules default to the Mix app's module and its `Web` module (`:my_app` → `MyApp`, `MyAppWeb`); `project_modules` overrides that, which an umbrella root needs. An import inside a `quote` is not reported: that is what `use MyAppWeb` hands every caller, so list those modules in `allowed` instead, along with any whose macros must be called unqualified. Test files and `test/support` are exempt. So is an import that supplies a function plug, like `phx.gen.auth`'s `import MyAppWeb.UserAuth` in the router, since `plug :fetch_current_scope_for_user` and `pipe_through [:require_authenticated_user]` only resolve a local or imported function.

```elixir
{SephiaCredo.Checks.ProjectImport,
 allowed: ["MyAppWeb.CoreComponents", "MyApp.TimeExpressions"]}
```

### RawRuntimeError

`raise "msg"` and `raise RuntimeError, ...` both lower to a `RuntimeError` exception. Error trackers (Appsignal, Sentry, etc.) group exceptions by module name — every distinct `RuntimeError` message becomes its own issue, hiding the signal in noise. Define a `defexception` module with a descriptive name and raise that instead.

### RepoInAshResource

Reaching for `Repo` from inside an Ash resource, change, validation, calculation, preparation or generic action goes around the framework that owns the data: no tenant scoping in the statement, no notifications, no authorization, and `updated_at` set by SQL rather than by Ash.

The message names the Ash equivalent for the call it found, so the report comes with the fix attached:

| Found | Message points at |
|---|---|
| `Repo.insert_all` | the resource's create action, or `Ash.bulk_create/4` |
| `Repo.update_all` | `Ash.bulk_update/4`, or `Ash.update_many/4` when each row takes different values |
| `Repo.delete_all` | the resource's destroy action, or `Ash.bulk_destroy/4` |
| `Repo.query` / `query!`, `Ecto.Adapters.SQL.query/query!` | the resource's action; `Ash.update_many/4` for a per-row bulk write |

The "raw SQL is faster for bulk writes" defence usually costs one statement either way — `Ash.update_many/4` compiles to a single `MERGE` when every change is atomic.

A `Repo.query` is exempt only when the statement is a literal that is *provably* a read: it begins with `SELECT` or `WITH` and mentions no `INSERT`, `UPDATE` or `DELETE`. A PostGIS geometry transform touches no table and leaks no tenant, so reporting it would be a report with no fix behind it.

SQL assembled at runtime is **not** exempt. Being unable to read a statement is not evidence that it is a read, and staying quiet there would miss a dynamically built `UPDATE` — exactly the case this check exists to catch. `Repo.transaction/1` and `Repo.rollback/1` execute no statement of their own and are never reported.

Any alias whose last segment is `Repo` matches. `extra_resource_modules` names project wrappers that themselves `use Ash.Resource` — without it the check is silent in a codebase where resources say `use MyApp.Resource`.

### ShadowedAlias

Two aliases in one scope ending in the same segment resolve to one name, and the last one wins. `alias Route.Delete` followed by `alias Stop.Delete` makes every `Delete.` call in that module reach `Stop.Delete`; the first alias is unreachable. Elixir reports nothing — it is not a redefinition error, there is no warning, and both aliases count as used.

Distinct full names guarantee nothing, because an alias resolves to its final segment only. That makes this a standing hazard for any rename that moves a module under a new parent: `Route.Delete` and `Stop.Delete` are unambiguous in a directory listing and identical at the call site. Measured on one reorganisation of a 326-module namespace, two such pairs reached a green test run before anyone noticed — `RouteWorker.Supervisor` against `CompanyWorker.Supervisor` broke 10 tests, `Route.Delete` against `Stop.Delete` broke 4 — and nine more pairs were latent, waiting for the first file that wanted both.

Fix it at the alias with `:as`, not at the call site. An explicit `:as` is never reported even when it collides — that spelling is a deliberate choice a reader can see. Only the implicit final segment is.

Scope is read the way `alias` itself is scoped, so only two aliases that reach the same code collide. Sibling modules in one file may each alias a different `Delete`, and so may two function bodies, two `case` branches, or a `quote` and the module defining it — an alias a `__using__` injects lands in the caller's scope, not in the macro's own.

### StructComparisonOperator

Elixir's comparison operators (`<`, `>`, `==`, etc.) use Erlang's term order on structs, which walks fields in declaration order. For most calendar/numeric structs this produces silently incorrect results — for example, `Decimal.new("1.0") == Decimal.new("1.00")` returns `false`, and `Decimal.new("1.5") > Decimal.new("2")` returns `true`. This check enforces the use of `Date.compare/2`, `DateTime.compare/2`, `Decimal.compare/2`, `Version.compare/2`, etc. instead. Built-in coverage: `Date`, `Time`, `DateTime`, `NaiveDateTime`, `Decimal`, `Version`. Configurable via `extra_modules`.

The operators are treated asymmetrically. For `<`, `>`, `<=`, `>=`, one recognisable side is enough to flag — those operators are only meaningful on ordered structs anyway. For `==` and `!=`, *both* sides must be recognisable struct values, so a comparison like `record.field == ~U[...]` is left alone: the left side could just as easily be `nil`.

Ordering functions compare by term order too when they are given no sorter: `Enum.min/max/min_max/sort`, `Enum.min_by/max_by/min_max_by/sort_by`, and `Kernel.min/2`/`max/2`. A `DateTime`'s fields compare in key order, `day` before `month` and `microsecond` before `minute`, so `Enum.min([~U[2026-12-01 00:00:00Z], ~U[2026-11-30 00:00:00Z]])` is 1 December, and `~U[2026-11-30 10:03:00.000000Z]` is the later of it and `~U[2026-11-30 10:05:00Z]`. The fix is to pass the module, which makes the call use its `compare/2`: `Enum.min(times, DateTime, fn -> nil end)`, `Enum.sort_by(orders, & &1.inserted_at, {:desc, DateTime})`, `Enum.sort(dates, Date)`.

A call counts as having no sorter when it has none at all, only an empty fallback (`Enum.min(times, fn -> nil end)`, `Enum.max_by(xs, mapper, fn -> nil end)`), `:asc`/`:desc`, or a term-order capture such as `&<=/2`. A module, a `{:asc | :desc, Module}` tuple, any other function or a variable is a sorter, and the call is left alone.

It is reported only when the values compared look like structs. For a `_by` variant those are the mapper's results; otherwise the check follows the enumerable back to the nearest `Enum.map/2` mapper, or the start of the pipeline, over steps that keep the elements (`Enum.reject/filter/uniq/take/drop/dedup/concat/reverse/sort…`, `List.flatten/1`), and gives up at any other step, such as `Enum.flat_map/2`. The values look like structs when they are:

- **visibly structs** — a sigil, a struct literal, a list literal holding one, `Date.range/2`, or a call that returns a struct, such as `DateTime.utc_now/0`, `DateTime.shift/2`, `DateTime.to_date/1` or `Decimal.new/1`. A call to the same modules that returns something else — `DateTime.diff/2`, `DateTime.to_unix/1`, `NaiveDateTime.to_gregorian_seconds/1` — is not, so `|> Enum.map(&DateTime.diff(&1, departure)) |> Enum.max()` is left alone. `min/2` and `max/2` are reported on visible structs only.
- **named like times** — a field (`& &1.inserted_at`, `fn o -> o.time_window_start end`, `& &1[:due_date]`), a variable destructured from such a key (`fn {%{occurred_at: at}, _} -> at end`), or the variable at the start of the pipeline (`times`, `dates`), whose name matches a `temporal_names` regex. The default matches `*_at`, `*_ats`, `*_on`, `*_date(s)`, `*_datetime(s)`, `*_time`, `times`, `deadline(s)` and `time_window_start`/`_end`, and not integer units such as `*_s`, `*_ms`, `*_seconds`, `*_minutes`, `*_unix` or `*_count`, nor `*_times` (often a list of seconds), `from`, `to`, `start` or `end`. Set `temporal_names: []` to report visible structs only.

The message names the fix with the module: the one the struct comes from, or `Date` for a date-like name (`*_date`, `*_on`, `dates`) and `DateTime` for any other. `ordering: false` turns the ordering part off. `extra_modules` applies to it, with `new`, `new!`, `now`, `now!`, `utc_now`, `parse!`, `add`, `sub`, `shift` and `truncate` counted as returning the module's struct.

### TrivialWrapperFunction

A private function whose whole body is one call to another module, passing its parameters straight through, adds a name and nothing else — and hides which module actually does the work. Call the target at the call site and delete the wrapper.

A wrapper that earns its keep is not reported: supplying an argument (`defp fetch(id), do: Repo.get(Thing, id)`), supplying an option, reordering or transforming arguments, matching a pattern, guarding, or carrying a default. Nor is one that adds a `rescue`, `catch`, `else` or `after` clause — that handler is usually the whole reason the wrapper exists, and deleting the wrapper would delete it too. Only single-clause `defp` is reported — a public delegation is what `defdelegate` is for.

### UndefinedDocReference

A backticked module reference that names no module is a dead link. The compiler keeps code honest through a rename and says nothing about prose, so `@moduledoc`, `@doc`, `description:` strings and the module names inside `raise` messages all keep pointing at whatever the module used to be called. `mix docs` is the only thing that would have caught it, and most projects do not build docs in CI.

A staged refactor breaks it the other way too: when one rename is split across several pull requests it is tempting to write the prose for the name the module will have at the end. Measured over one such branch — 170 files, the first of eight slices — 45 references across 26 names pointed at modules that did not exist yet, alongside 20 `Logger` prefixes and one `raise` message.

A reference resolves if it matches any module in the project or in a dependency, **by suffix** — `ModelBuilder.Clients` resolves to `Zelo.Planner.Exvrp.ModelBuilder.Clients` the way a reader resolves it, because that is how the `alias` at the top of the file reads. A nested module resolves under its full name, so a `defmodule Params` inside `ExVrp.PenaltyManager` answers to `ExVrp.PenaltyManager.Params`. Modules `Mox.defmock/2` creates are collected too, including when the mock name resolves through an alias in scope. A trailing `.function/2` is stripped before the name is looked up.

A name a supervision tree registers resolves as well, because docs name a registered process exactly the way they name a module and no module ever answers to it. Any module-shaped value passed as `:name` counts — `{Phoenix.PubSub, name: MyApp.PubSub}`, `{Registry, keys: :unique, name: MyApp.StopRegistry}` — collected from anywhere in the scanned tree, not only the file that documents it. It is the `:name` key that is matched and not the child spec around it, so a `name:` elsewhere resolves its value too; that costs a report on a rotted reference whose name happens to sit behind some other `name:`, which is the price of not hard-coding what a child spec looks like.

Only backticked references are reported — an unquoted module name in a sentence is prose and is left alone. So is a bare word spelled like a proper noun: two capitals in a row are an acronym, which keeps `` `PostgreSQL` ``, `` `OpenAPI` `` and `` `GraphQL` `` out, and a short built-in vocabulary covers the ones shaped exactly like a module, such as `` `GitHub` `` and `` `TypeScript` ``. A dotted name or one carrying `fun/arity` is unambiguous and always reported.

`extra_name_paths` reaches names the scanned tree never contains, and is the answer whenever a whole *class* of reference reports. Credo scans `lib/`, `test/` and friends, so a module under `priv/repo/migrations` is real and unresolvable at once; an `.ex`/`.exs` path listed here is parsed for its `defmodule`s. Any other extension is read for capitalised words instead, which is how a Phoenix project resolves the LiveView hooks its docs name.

```elixir
{SephiaCredo.Checks.UndefinedDocReference,
 extra_name_paths: ["priv/repo/migrations/*.exs", "assets/js/hooks.ts"]}
```

That is worth more than ignoring such a name: point at `assets/js/hooks.ts` and a hook renamed on the JavaScript side reports here, which is the whole point of the check — ignoring it would leave the doc silently wrong instead.

`ignore` is for the residue: the occasional capitalised prose word, a SQL keyword in a query doc, a class in a sibling repo no path can reach. Entries may be strings or unquoted module names — `ignore: ["MapProviderHolder"]` and `ignore: [MapProviderHolder]` both work. Prefer fixing a reference over ignoring it — that list is for things that were never modules, not for links that rotted — and a growing list means a missing `extra_name_paths` entry.

### UnusedSetupKeysInTests

This is the unused-variable warning the compiler cannot give you. ExUnit has no lazy `let`: every key a `setup` returns is built for every test in its scope, whether that test looks at it or not.

```elixir
setup do
  company = insert(:company)
  %{company: company}
end
```

`company` looks used — it is in the return map — so the compiler stays quiet. It is only genuinely used if some test reads `:company` off the context, and the compiler cannot see across that boundary. If none does, `insert(:company)` runs for every test in scope and the row is thrown away. The check reports the binding line, so the fix is to delete that line and its key.

A test consumes a key by destructuring it — in its head (`test "...", %{key: v}`) or anywhere in its body (`%{key: v} = ctx`) — by reading it off its context binding (`ctx.key`), or by handing the context to a `def`/`defp` **in the same file** that does either — so the common `analyze(ctx, ...)` helper pattern is understood. A context handed to something the check cannot read (an imported or remote function) makes the test opaque, and an opaque test suppresses the report rather than risking a false positive.

A key whose variable the setup also uses for something else is not reported — dropping `%{company: company}` from the map deletes nothing if `depot = insert(:depot, company: company)` still needs it. When a whole chain is dead, every link is reported at once rather than one layer per run.

Before deleting a key to satisfy this check, confirm nothing reads it. See [usage-rules.md](usage-rules.md) for why that order matters.

### UnusedSetupKeysPerTest

The narrow companion to `UnusedSetupKeysInTests`. Where that one asks whether *any* test uses a key, this one asks whether *this* test uses any key at all, and flags a test that consumes none of the fixture in scope for it.

It deliberately says nothing about a test that consumes *part* of a shared fixture — different tests reading different parts of one setup is what `setup` is for.

Known limitation: a test can depend on a fixture without naming it, when `setup` inserts rows that the code under test then queries. This check cannot see that and will flag such a test — disable it for those files rather than deleting the setup.

### UtcCalendarDate

`Date.utc_today()` is the date at midnight UTC. If the project's business day is a local timezone, that is the *previous* day's date for the first hours of every local day — one hour in winter, two in summer for a zone like `Europe/Amsterdam`. The code is right for 22 hours and wrong for two, which is why it survives review, CI and manual testing and surfaces as a bug report from whoever was working at 00:30.

Three spellings are reported, all of which produce a `Date`:

```elixir
Date.utc_today()
DateTime.utc_now() |> DateTime.to_date()
NaiveDateTime.utc_now() |> NaiveDateTime.to_date()
```

A bare `DateTime.utc_now/0` is **not** reported. A UTC instant is the correct way to hold a point in time and is what should be stored; only collapsing one to a calendar date commits to a day boundary. That line is what keeps the check quiet in the many places that legitimately want "now", and it is why the check needs no timezone literal to configure — it fires on the shape of the conversion, not on which zone the project uses.

Test files are checked too, and exempting them is what lets the drift back in: a fixture dated in UTC and a filter resolving dates locally disagree for exactly those two hours, so a suite reads as green at 14:00, red at 00:16, and flaky to everyone. Measured on one 2200-file project, 39 such call sites across 18 test files turned the suite red at 00:16, alongside two user-visible defects in application code — a maintenance window reported as inactive between 00:00 and 02:00, and an order form whose time dropdown offered yesterday's date while the field beside it defaulted to today's, failing a same-day validation.

`local_date_call` names the project's own helper so the message says what to write instead of only what is wrong:

```elixir
{SephiaCredo.Checks.UtcCalendarDate, local_date_call: "LocalTime.today()"}
```

A project that genuinely keys its data on the UTC day should disable this check rather than fight it. Individual UTC-keyed values — a UTC-partitioned object key, a retention cutoff defined in UTC — are the case for `# credo:disable-for-next-line`.

## Opt-in checks

### SysGetStateWithoutTimeoutInPoll

Inside a polling fn (configurable via `poll_functions:`, defaults to `[:wait_until]`), `:sys.get_state(pid)` without an explicit timeout uses the default 5-second timeout. If the GenServer is blocked (e.g. by cascading PubSub), the call raises `:exit` — which `rescue` doesn't catch — and the test crashes. Pass a short explicit timeout AND wrap in `try ... catch :exit, _ -> false`. Add this check manually to `.credo.exs` if you use poll-style test helpers.

## Layout checks *(opt-in)*

Three checks hold a codebase to one convention: a module lives at the path its name spells, a test mirrors its module's file, and no two modules end in the same name. They are not in the generated config because they encode a layout rather than a pitfall; enable the ones whose layout you follow.

`UniqueModuleName` and `TestLayout` read modules from other files, once per run. They resolve `included_paths` and `lib_paths` against the folder holding the checked file's `lib/` or `test/`, so in `credo diff` the merge-base pass reads the merge-base tree.

### ModuleLayout

A module under `included_paths` lives at the path its name spells:

```text
MyApp.Planner.Solver.ModelBuilder  lib/my_app/planner/solver/model_builder.ex
MyApp.Geography                    lib/my_app/geography/geography.ex
MyApp.Planner.Route.Worker         lib/my_app/planner/resources/route/worker.ex
```

A domain module may sit in its own folder, as `MyApp.Geography` does, and `resources` is a folder that is never part of a name, so it is ignored on both sides. Ash resource code is skipped, since its placement is a convention of its own. The fix is a `git mv` that keeps the module name.

### TestLayout

A `<Module>Test` mirrors `<Module>`'s file, so `lib/my_app/route/changes/set_current_stop.ex` is tested in `test/my_app/route/changes/set_current_stop_test.exs`. A module's tests may be split over `<module>_<part>_test.exs` files beside the main one. A test named after anything else, such as a feature or a flow, is named after its own path, as `ModuleLayout` holds `lib/` modules to theirs: `test/my_app/planner/route_lifecycle_test.exs` defines `MyApp.Planner.RouteLifecycleTest`. So a test still named after a module that has since moved is reported rather than skipped. `name_free_folders` (default `["resources"]`) lists folders that never appear in a module name, such as a Phoenix app's `live`, and `test/support/` is skipped. `lib_paths` (default `["lib"]`) lists the folders whose modules tests are matched against. The fix is a `git mv`, in the same PR as the module's.

### UniqueModuleName

No two modules under `included_paths` end in the same name. `alias A.DepotDay` followed by `alias B.DepotDay` compiles, and every later `DepotDay` means the second. `ShadowedAlias` catches the collision in the file where it happens; this check keeps it from being possible. The fix is a rename.

## Query cost checks *(opt-in)*

Five checks for database work that multiplies with the rows. They report facts the code shows, not style: each names the call, the line it is reached from, and why it runs that often, and suggests the batched form. The four Ash ones read the compiled project, so run Credo after `mix compile`; without a compiled project they see less, never more.

These checks are experimental: what they report, and the parameters they take, may still change between patch releases as they meet more codebases. Pin an exact version if a change in their reports would block your CI.

In `credo diff` both passes read the same compiled project, the branch's, since the merge base is only checked out, never compiled. A report that depends on another module — a change's `atomic/3`, a bulk call elsewhere — therefore appears in both passes and counts as kept: diff mode never calls it new on a file the branch did not touch, and never blames the branch that caused it either. The checks give the same answer however busy the machine is, so the two passes agree.

A call counts as a database call only when it certainly is one: the `Ash` read and write API, an Ecto repo, `Oban.insert/2` or a function the compiled module shows calling it, and a code interface of a create, read, update or destroy action on a resource with a database data layer. Generic actions, calculation interfaces, `lazy?: true` loads and resources kept in memory may never query, so they are not counted.

### AshActionInLoop

`AshActionInLoop` follows the module's own functions, and only the clauses a literal argument can match (`toggle(socket, id, true)` never runs the `false` clause). It does not report loops of a fixed length — over a list literal (not `[head | tail]`), a module attribute, a range between constants, `Map.values/1` of one, a variable its function binds only to one, or a zero-arity function the compiled module shows returning one — nor one bulk call per `Enum.group_by/2` group or `Enum.chunk_every/2` chunk, nor an element that carries its own query (`Ash.count(query_fun.())`), nor a `for` whose body defines tests or functions, which runs at compile time (the tests and functions it defines are checked like any other), nor a call in `Enum.reduce`, `reduce_while`, `map_reduce` or `Stream.transform` that takes the accumulator and whose result becomes the next one, which cannot run before the previous element's call returned: `Enum.map_reduce(routes, start, fn route, start -> result = recalc(route, start); {result, ended_at(result)} end)`. A call the accumulator only collects, like `create(item)` in `fn item, {:ok, acc} -> ... end`, is still reported. The advice depends on the call: one read filtering `id in ^ids`, `Ash.bulk_create/4`, `Ash.bulk_update/4` when every record gets the same input or `Ash.update_many/4` when each gets its own, `Ash.bulk_destroy/4`, `Oban.insert_all/2`, or one SQL statement over an array. One insert per job is left alone for a worker that sets `unique`, since the Basic engine does not check uniqueness in `insert_all`.

Test code is not checked: `*_test.exs` files and anything under `test/` that is not under `lib/`, such as `test/support`. A test's loop runs over a handful of fixture rows, so creating them one by one costs nothing worth saving, and a bulk call in its place makes the setup read less like the code it exercises. `include_tests: true` checks it too.

### DeepLoad

`DeepLoad` counts relationships from the compiled resource, only where it knows the resource: a read action's `prepare build(load: ...)`, a code interface's `load:`, and `Ash.read/2`, `Ash.get/3` or `Ash.Query.load/2` on a named resource. Module attributes are followed anywhere in the tree. Manual relationships and ones into resources kept in memory are not counted.

Where the caller needs one value of a relationship (a count, a sum, an existence check), an aggregate or an expression calculation returns it in the main query. Where it needs the related records, keep the load: it is already one query per relationship however many rows there are, and reading them per record instead is the N+1 the load avoids.

### MissingAtomicCallback

A change or validation without `atomic/3` silently decides that every update or destroy running it cannot be atomic. Try to make it atomic first: an expression for a value the database can compute, `{:ok, change(changeset, opts, context)}` for a change that only adds an `after_action` hook reading the updated record, or a failing condition and its error for a validation. Only when it really cannot be, return `{:not_atomic, "the reason"}`, so the next reader knows it was decided. A module the compiled project runs on nothing but creates is not reported, since `atomic/3` is never called for a create.

### QueryWithoutBatchCallback

`QueryWithoutBatchCallback` reports a `validate/3` or `change/3` (including the hooks it adds) that reaches a database call while the module lacks `batch_validate/3` or `batch_change/3`: Ash then calls it once per record in a bulk action.

It reports a change or validation only when a bulk action can run it, read from the compiled project. A resource's global `changes` and `validations` run in every action of their types, bulk ones included, so those always count. One listed on an action counts when the action can run in bulk: it is a primary action (`manage_relationship`, `cascade_destroy`, `cascade_update` and AshArchival run those in bulk by default), an `Ash.Signals` listener, named in an `Ash.bulk_create/4`, `Ash.bulk_update/4`, `Ash.bulk_destroy/4` or `Ash.update_many/4` call or a `cascade_*`/`manage_relationship` option, or its code interface is called with anything the code does not show to be one record. An action or resource passed as a variable is followed to the atoms it can hold — a private function's callers, a lambda's collection — and matches every one when it cannot be. A value counts as one record when it is a struct, map or id, the record a get or single-record write returned, one element of a collection, or when the caller handles the result as `{:ok, record}`, which a bulk call never returns. So an action a job runs on the one record it loaded, like a custom zone's `:calculate_entry_points`, no longer makes its change a report; it becomes one the day a caller runs that action in bulk. A module no compiled resource uses is reported as before. The project's index is built once per run, about three seconds on a 2900-file project. What it cannot see: an action run in bulk by a dependency other than Ash, through `apply/3`, or by a `manage_relationship` whose options are not written out; AshGraphql and AshJsonApi run their actions on one record per request.

An action hook's work moves to `after_batch/3`. Transaction hooks have no batch form, since the batch callbacks run inside the transaction, so a change whose transaction hook does work is per record by design and is not reported. When it tells another resource what happened, an `:after_action` signal (`Ash.Signals`) fits: declare it on the action with `emit`, or emit it with `Ash.Signals.emit_many/5` from `after_batch/3` when it carries data that is not an attribute. A bulk action emits `:after_action` signals once per batch, and a create, update or destroy listener, or a generic one with `batch?: true`, handles the batch in one call. A notifier's `notify/1` runs once per notification; what it reads belongs in `load/2`, which Ash loads for the whole batch. An insert of a job whose worker sets `unique` does not count, in a hook or in `notify/1`, since `Oban.insert_all/2` does not check uniqueness on the Basic engine; a query after it still does.

### RollbackOnSuccess

A transaction that rolls back when its work succeeds is a preview built by doing the work: every write, hook and notification runs and is then thrown away. It costs as much as the real thing, and a page that shows the preview and then commits pays twice.

```elixir
Repo.transaction(fn ->
  case run(load_bearer, scans) do
    {:ok, stats} -> Repo.rollback({:planned, stats})
    {:error, reason} -> Repo.rollback(reason)
  end
end)
```

Predict the outcome from what the writes would read: load that state once and compute the effects in memory. A rollback on the error path is fine; the check reports one on the `{:ok, _}` path or as the transaction's last expression. `{:ok, nil}`, `{:ok, false}` and `{:ok, []}` count as a read that found nothing, not as success.

### UnneededRequireAtomicFalse

`UnneededRequireAtomicFalse` asks Ash: it builds the action with `Ash.Changeset.fully_atomic_changeset/4`, which runs every change's and validation's `atomic/3` without touching the database. Those callbacks, and the action's default functions, are your code, so each action is built in a process of its own: one that raises, exits, waits five seconds on something other than loading code, or runs away leaves the action unreported. Waiting for the code server does not count, so the answer does not depend on how busy the machine is — which matters in `credo diff`, whose base pass runs first in a colder VM. When a change adds a hook in `change/3` that its `atomic/3` leaves out, directly or through the module's own functions, the message names it, since removing the option stops that hook from running. An action that un-archives a row on an `AshArchival` resource is not reported: the read an atomic update finds its row through hides archived rows unless it is in `exclude_read_actions`.

Building atomically is not behaving the same. On the atomic path Ash calls each change's `atomic/3` instead of `change/3`, and a bulk update never reads the row into `changeset.data`, so a change that reads the record's previous value there — the status an order moves from, say — has to express that read as an expression in `atomic/3`. The message says to check what the changes read from the old record before removing the option.

### Edge cases

Run against two production Ash codebases (about 630 reports), three reports were wrong, and all three for the same reason: a collection that holds at most one element because of something outside the code, a partial unique index or `top: 1` on an external API. Some ten to fifteen more were right but deliberate: a loop where each step reads what the previous one wrote, locks taken one by one in a fixed order, a per-row fallback after a bulk insert failed. `AshActionInLoop` recognises a step that reads what the previous one wrote when it goes through a reduce's accumulator; the rest is not visible in the code, so the checks cannot tell. Make the single row explicit in the code where you can (match `[row]`, update by query). Where the bound is a domain invariant the code cannot show, name the function in `.credo.exs` with the reason, rather than marking the line with a `# credo:disable` comment:

```elixir
{SephiaCredo.Checks.AshActionInLoop,
 allow: [
   {MyApp.Routes.UnassignDriver, :handle_routes,
    "A driver overlaps at most one route, and :unassign_driver streams per record anyway"}
 ]}
```

`AshActionInLoop`, `PreloadInLoop` and `QueryWithoutBatchCallback` take `allow`. An entry is `{Module, :function, "reason"}` or `{Module, :function, arity, "reason"}` and exempts every report inside that function — for `QueryWithoutBatchCallback`, the callback the report is on (`:validate`, `:change`, `:notify`). The reason is required, and an entry without one stops the run: the config is where the next reader finds why the loop is fine, and one list is easier to review than comments spread over the code. `mix credo explain` lists each check's limits.

## Usage rules for AI agents

This package ships a [usage-rules.md](usage-rules.md) consumed by [usage_rules](https://hexdocs.pm/usage_rules). It documents how to respond to each check — in particular, that a report is a suspicion to verify rather than a licence to delete code:

```bash
mix usage_rules.sync AGENTS.md sephia_credo
```

## Contributing

1. [Fork](https://github.com/sephianl/sephia_credo/fork) the repository
2. Create your feature branch (`git switch -c my-new-check`)
3. Apply formatting and make sure tests pass (`mix format`, `mix test`)
4. Commit your changes
5. Open a pull request

## License

MIT - see [LICENSE](LICENSE) for details.
