# SephiaCredo usage rules

SephiaCredo is a set of [Credo](https://hexdocs.pm/credo) checks. It adds no runtime code — it
only reports. Everything below is about how to *respond* to what it reports.

## Start here: a check reports a suspicion, not a fact

Every check here reads the AST of one file. It cannot run the code, follow a call into another
module, or know what a fixture inserts into the database. So a report means "this looks wrong from
here" — it is a prompt to verify, not a verdict.

The failure mode this causes is specific and expensive:

```elixir
# credo says: "Setup returns keys never used by any test: :model, :solve_context"
setup do
  {:ok, model, virtual_to_real} = ModelBuilder.build_model(routing_info)

  %{model: model, solve_context: %{virtual_to_real: virtual_to_real}, plan_information: %{...}}
end

test "measures a cross-route cluster", ctx do
  {verdicts, _} = analyze(ctx, [split_cluster("1000A")], far_future())
  ...
end

defp analyze(ctx, clusters, deadline) do
  CounterfactualSplit.analyze(clusters, ctx.model, ctx.solve_context, ...)
end
```

Deleting `model:` and `solve_context:` makes the check pass and every test in the block fail with
`KeyError: key :model not found`. The keys *were* used — through the helper. (Modern SephiaCredo
resolves same-file helpers, so this exact case no longer reports, but the shape of the mistake
generalises to every check here.)

**Rule: never delete code, data, or arguments to satisfy a check until you have found where the
thing is used and confirmed it is genuinely unused.** Run the test file after the change, always.

## How to respond to a report

1. Read the message and open the reported line.
2. Verify the claim. For the setup-key checks, follow where the context goes — a `defp` in the same
   file, a helper in a `Support` module, a `%{ctx | ...}` copy.
3. Fix the cause the check names, not the symptom. Usually that means restructuring (move a fixture
   into a narrower `describe`; take the value out of the context), not deleting.
4. If the check is wrong, silence it narrowly and say why:

   ```elixir
   # credo:disable-for-next-line SephiaCredo.Checks.UnusedSetupKeysPerTest
   # the setup inserts the rows this test queries by name
   test "finds every active depot", _ctx do
   ```

   Then open an issue — a false positive is a bug in the check.

## Checks

### `AppendInLoop` (refactor)

Flags `list ++ [item]` inside `Enum.reduce`, `for/reduce`, `Enum.flat_map_reduce` or a recursive
function. `++` copies its left-hand list, so appending in a loop is O(n²).

Only the accumulator on the **left** is flagged. `item ++ acc` is prepending, not appending, and is
not reported; neither is a loop-invariant list built for a call, nor `acc ++ f(acc)`, which needs
the accumulator in order and has no prepend-and-reverse form. In a recursive function only a whole
parameter counts as the accumulator — a variable destructured out of one is a piece of it, and a
piece is bounded by the whole.

Fix by prepending and reversing once: `Enum.reduce(items, [], &[&1 | &2]) |> Enum.reverse()`. Do
not "fix" it by moving the `++` behind a function call — the cost is the same.

### `AshCodeInterfaceReadWithArgs` (warning)

Flags `define :name, action: :read, args: [...]` in an Ash `code_interface` block. Ash's generic
`:read` action declares no inputs, so the generated function raises
`Ash.Error.Invalid.NoSuchInput` at runtime — often swallowed by a `{:error, _}` branch in a
LiveView, so the page silently does nothing.

Fix by defining a real read action that declares those args, and pointing the interface at it.

### `AssertWithoutAssertion` (warning, test files)

Flags `assert pattern = expr` where the pattern only introduces fresh bindings that are never used
afterwards. A bare variable pattern always matches, so the assertion tests nothing.

Fix by asserting on the bound values afterwards, or use `assert match?(pattern, expr)`. Deleting
the line is also valid — but only once you know what the test meant to assert.

### `ChangelogInDoc` (readability)

Flags a `@moduledoc`, `@doc`, `@typedoc` or `@shortdoc` that narrates the code's own history —
what the module used to do, which alternative was rejected, which incident prompted a fix.

Put that in the pull request, where it is dated and attributed. A doc is read by people who
never saw the old shape, and the note outlives the rename that invalidates it.

`used to` is matched as past habitual only: a copula, `never`, `not`, or a sentence boundary
before it marks the passive participle (`boundaries used to classify severity`), which is not
reported. A bare subject cannot be told apart from the real thing, so `a key used to decide`
still reports. `leftover`, `previously` and `originally` are left out of the defaults because
they double as domain vocabulary; add them through `indicators`, which takes strings or regexes.

### `DisproportionateModuleDoc` (readability)

Flags a `@moduledoc` that is large relative to the module it documents. Absolute length measures
nothing; the ratio finds small modules, which is where design notes get parked.

Three shapes, all of them the code's job rather than the doc's: a rule stated as prose and
enforced nowhere (a contract every caller must honour — write the function that applies it), prose
restating data held elsewhere (a set spelled out in a doc while the code reads it from config),
and a design note about a different system entirely.

Moving the prose into the functions' `@doc`s is not a fix: it clears the report and enforces
nothing. Make the paragraph unnecessary with a better name, a pattern or a guard.

Expect a large first reading on an existing codebase — `credo diff` absorbs it as the baseline.
Load-bearing docs for *this* code are the case for `# credo:disable-for-next-line`.

### `EnumAtInLoop` (refactor)

Flags `Enum.at(enumerable, i)` with a computed index inside `Enum.*`/`Stream.*` iteration,
`Task.async_stream`, or a `for` comprehension. `Enum.at` walks the enumerable to reach the index, so
calling it per element makes the loop O(n²).

Fix by indexing once outside the loop — `Map.new(Enum.with_index(rows), fn {r, i} -> {i, r} end)` —
or, when the collections line up positionally, iterate them together with `Enum.zip/2` and drop the
index. A non-negative integer-literal index is bounded work and is not reported. A negative one is
reported: reaching `-1` walks to the end. Hoist it — the enumerable does not change per iteration.
`List.last/1` is the same O(n) walk and is not a fix.

**Before acting, check how big the collection is.** The check cannot see that, so `Enum.at` over a
three-element config list is reported exactly like a walk over a large matrix. Both are O(n²); only
one is worth changing. If it is small and fixed, silence the line rather than restructuring. Test
code (`*_test.exs`, `test/support`) is not checked unless `include_tests: true` is set.

### `KeywordBagParameter` (refactor)

Flags a parameter the body only reaches into with `Keyword.get/fetch/fetch!/take/has_key?`. Reading
three or more distinct keys off one parameter means it is a parameter list in disguise.

Fix by naming the keys as parameters — the issue message spells out the signature. Do **not** "fix"
it by renaming `opts`: detection is by shape, so the report is unchanged and nothing improved. A
keyword list that is purely forwarded is never reported, and neither is one the body reads keys off
*and* passes on whole, nor an `@impl` callback whose arity the behaviour fixes.

Tune with `min_keys` (default 3) and `ignored_keys` (framework keys that get forwarded, not named).

### `MapAsSet` (refactor)

Flags `Enum.member?(Map.keys(map), key)`, its pipe form, and `key in Map.keys(map)` — all the same
AST. Each builds the full key list and scans it, where `Map.has_key?(map, key)` answers in O(1).

Fix with `Map.has_key?/2`. If the thing is conceptually a set rather than a map you are indexing,
`MapSet.member?/2` is also constant time. `Map.values/1` membership is not flagged — there is no
constant-time equivalent, so there would be no fix to suggest.

### `MultiStepMutationWithoutTransaction` (warning)

Flags a function performing 2+ database mutations without `Repo.transaction/1`, `Ash.transaction/2`,
or `Ecto.Multi`. If the second write fails, the first is already committed and the row set is
half-updated.

Counts `Repo.*` writes (any alias ending in `Repo`), direct `Ash.*` mutations, and Ash code-interface
calls on resources listed in `ash_resources:`. Local mutating helpers are followed, so moving the
writes into private functions does not hide them.

Branches are not summed — a `case`/`cond`/`if`/`with`/`fn`/`try` contributes its worst branch, not
the total, and a function-level `rescue`/`catch`/`else`/`after` reads the same as the `try` it lowers
to. Writes are counted per call site, so a single write inside a loop counts as one. Test files are
skipped entirely (the ExUnit sandbox rolls each test back).

Fix by wrapping the sequence in a transaction. Do not "fix" it by moving one write into a helper —
the check follows local calls, and the atomicity problem is unchanged either way. If the writes are
deliberately non-atomic — progress or telemetry committed ahead of the work it describes — add the
function to `excluded_functions:` rather than restructuring it.

### `PatternMatchInFunctionHead` (refactor)

Flags a single-clause function whose entire body is a `case` on one of its own parameters. Those are
function clauses written the long way.

Fix by moving each `case` pattern into its own function head. Only the unambiguous shape is reported
— one clause, no guard, whole body is a `case` on a bare parameter with more than one branch, and no
`rescue`/`catch`/`else`/`after` clause on the function — so a report here always has a mechanical
fix.

### `PreloadInLoop` (warning)

Flags `Repo.preload` or `Ash.load` inside `Enum.*`/`Stream.*` iteration, `Task.async_stream`, or a
`for` comprehension: one query per element, the textbook N+1.

Fix by loading the collection once — `Repo.preload(users, :posts)` or `Ash.load(records, :items)`;
both take a list and batch the queries. Only per-element regions are examined, so the batched call
that *feeds* a loop is already correct and is not what the report is pointing at — read the line
number before rewriting anything. Test code (`*_test.exs`, `test/support`) is not checked unless
`include_tests: true` is set: a load per fixture row costs nothing worth saving.

### `ProcessSleepInTests` (refactor, test files)

Flags `Process.sleep/1` in test bodies, `setup`, and `setup_all`. It trades suite time for
flakiness on slower machines.

Fix with `assert_receive`, `assert_eventually`, or a polling helper that waits on the actual
condition. Raising the sleep duration is not a fix.

A sleep inside a bounded retry helper — a `def`/`defp` that calls itself with one argument
decremented by a literal — is exempt. That sleep is the backoff between attempts, which is what the
fix above asks you to write.

### `ProjectImport` (design)

Flags `import` of the project's own modules outside test files and `quote` blocks. An import that
supplies a `plug :name` or `pipe_through` function plug is not reported.

Fix by aliasing the module and qualifying its calls, components included (`<Helpers.row />`). Do
not move the import into a `quote` or a test-support module to dodge the report. A module whose
macros must be called unqualified belongs in `allowed`, and adding it there is the project's call,
not a fix to make silently.

### `RawRuntimeError` (warning)

Flags `raise "msg"` and `raise RuntimeError, ...`. Error trackers group by exception module, so
every distinct message becomes its own issue and the signal disappears.

Fix with a `defexception` module named for the failure.

### `RepoInAshResource` (warning)

Flags a statement-executing `Repo` call inside a module that uses `Ash.Resource`,
`Ash.Resource.Change`, `Validation`, `Calculation`, `Preparation` or `Actions.Implementation`. The
statement carries no tenant scoping, publishes no notifications, skips authorization, and sets
`updated_at` from SQL.

Fix by going through the resource's action. The message names the Ash equivalent for the call it
found — `Ash.bulk_create/4` for `insert_all`, `Ash.bulk_update/4` or `Ash.update_many/4` for
`update_all`, `Ash.bulk_destroy/4` for `delete_all`. For a per-row bulk write `Ash.update_many/4`
compiles to a single `MERGE` when every change is atomic, so reaching for raw SQL to save a round
trip usually saves nothing.

Reported functions are `query`, `query!`, `insert_all`, `update_all`, `delete_all` and
`Ecto.Adapters.SQL.query/query!`. A `query` is exempt only when its SQL is a literal that is
provably a read — begins with `SELECT` or `WITH`, mentions no `INSERT`/`UPDATE`/`DELETE`.

**Runtime-assembled SQL is reported.** If the report points at a `Repo.query!(sql, ...)` whose
statement is genuinely a read, that is the one case worth silencing with a
`# credo:disable-for-next-line` and a comment saying why — do not rewrite a working read to satisfy
it. The check cannot see the statement, and treating unreadable as safe would miss a built `UPDATE`.

`transaction`/`rollback` execute no statement of their own and are never reported.

Set `extra_resource_modules` if your resources say `use MyApp.Resource` rather than
`use Ash.Resource`. Without it the check has nothing to match and reports nothing at all.

### `ShadowedAlias` (warning)

Flags two aliases in one scope whose last segment is the same. An alias resolves to its final
segment only, so the later one wins every call site and the earlier is unreachable. Elixir emits
no warning and both aliases count as used.

Fix by giving one of them `:as`. A collision where either side already carries an explicit `:as`
is not reported.

### `StructComparisonOperator` (warning)

Flags `<`, `>`, `<=`, `>=`, `==`, `!=` applied to `Date`, `Time`, `DateTime`, `NaiveDateTime`,
`Decimal`, `Version` (plus anything in `extra_modules`). Erlang's term order compares struct fields
in declaration order, which is silently wrong: `Decimal.new("1.5") > Decimal.new("2")` is `true`,
and `Decimal.new("1.0") == Decimal.new("1.00")` is `false`.

Fix with the struct's own `compare/2`. For equality on `Decimal`, `Decimal.equal?/2`.

Also flags `Enum.min/max/min_max/sort`, their `_by` variants and `Kernel.min/max` given no sorter
(nothing, only an empty fallback like `fn -> nil end`, `:asc`/`:desc`, or `&<=/2`) when the values
compared are visibly structs (a sigil, a struct literal, a call such as `DateTime.utc_now/0`) or
carry a temporal name (`& &1.inserted_at`, a list named `times`; regexes in `temporal_names`).
Term order puts 1 December before 30 November. Fix by passing the module as the sorter:
`Enum.min(times, DateTime, fn -> nil end)`, `Enum.sort_by(xs, & &1.inserted_at, {:desc, DateTime})`.
If the values are not structs after all, such as ISO 8601 strings in a list named `dates`, silence
the line.

### `SysGetStateWithoutTimeoutInPoll` (warning, opt-in)

Flags `:sys.get_state(pid)` inside a polling function (`poll_functions:`, default `[:wait_until]`)
without a surrounding `try/catch :exit`. The default 5s timeout exits rather than raising, so
`rescue` does not catch it and the whole test crashes under load.

Fix by passing a short explicit timeout *and* wrapping in `try ... catch :exit, _ -> false`.

### `TrivialWrapperFunction` (refactor)

Flags a single-clause `defp` whose whole body is one call to another module, forwarding its
parameters unchanged.

Fix by calling the target directly at the call site and deleting the wrapper. Do not "fix" it by
adding a pointless argument to make it look non-trivial. Wrappers that supply an argument, reorder
or transform them, match a pattern, guard, carry a default, or add a `rescue`/`catch`/`else`/`after`
clause are already not reported.

### `UndefinedDocReference` (warning)

Flags a backticked module reference — in a `@moduledoc`, a `@doc`, a `description:` string, or a
`raise` message — that names no module in the project or in a dependency. The compiler keeps code
honest through a rename and says nothing about prose, so the reference keeps pointing at whatever
the module used to be called.

**Fix by finding the module the reference should name now, not by deleting the sentence.** A dead
reference usually means the thing it describes moved; the sentence is still true about the new name.
Check what replaced it before touching the prose.

A reference resolves by suffix, the way an `alias` reads it, so `ModelBuilder.Clients` is fine when
the project defines `MyApp.Exvrp.ModelBuilder.Clients`. Mox mocks and modules from dependencies
count as defined, as does any module-shaped value a supervision tree passes as `:name` —
`{Phoenix.PubSub, name: MyApp.PubSub}` makes `MyApp.PubSub` a name docs may use. A trailing
`.function/2` is ignored when resolving the name.

**When a whole class of reference reports, reach for `extra_name_paths`, not `ignore`.** It names
paths or globs the scanned tree does not cover: an `.ex`/`.exs` path is parsed for its `defmodule`s,
which is how a `priv/repo/migrations` module resolves, and any other extension contributes its
capitalised words, which is how `assets/js/hooks.ts` makes `RouteMapHook` resolve. Prefer it over
`ignore` even for JavaScript: a hook renamed on the JS side then reports here, where ignoring it
would leave the doc silently wrong.

```elixir
{SephiaCredo.Checks.UndefinedDocReference,
 extra_name_paths: ["priv/repo/migrations/*.exs", "assets/js/hooks.ts"]}
```

Use `ignore` only for the residue — a capitalised prose word, a SQL keyword inside a query doc, a
class in a sibling repo no path can reach. **Do not use it to silence a link that rotted**, and do
not un-backtick a real reference to make the report go away: that hides a dead link instead of
fixing it. A growing `ignore` list means a missing `extra_name_paths` entry.

During a staged rename, a reference to a name that does not exist *yet* is reported the same as one
to a name that no longer exists. The check cannot tell the two apart. If the branch deliberately
documents the end state, silence those lines for the duration rather than adding them to `ignore`.

### `UnusedSetupKeysInTests` (design, test files)

Flags fixture work a `setup` does that no test in its scope reads. This is the unused-variable
warning the compiler cannot give you: in `company = insert(:company); %{company: company}` the
return map counts as a use, so the compiler stays quiet — but if no test reads `:company`, the row
is inserted for every test in the block and thrown away.

A test consumes a key by destructuring it — in its head (`test "...", %{key: v}`) or anywhere in its
body (`%{key: v} = ctx`) — by reading it off its context binding (`ctx.key`), or by handing the
context to a `def`/`defp` **in the same file** that does either. A context handed to something the
check cannot read — an imported or remote function — makes the test opaque, and an opaque test
suppresses the report rather than risking a false positive.

The issue points at the binding line, not at `setup do` — that is the line to delete. A key whose
variable the setup also uses for something else is not reported, since removing it would delete
nothing.

Fix by deleting the binding *and* its key, *after* confirming nothing reads it — or by moving the
construction to the tests that need it. Dropping only the key is not a fix: the work still runs, and
you will silence the compiler warning it now raises by renaming to `_company`.

### `UnusedSetupKeysPerTest` (design, test files)

Flags a single test that consumes **none** of the keys in scope for it. ExUnit has no lazy `let`:
every key its `setup` returns is built for every test in scope, so a test that reads nothing from
the fixture still pays for it, usually in database rows.

It deliberately says nothing about a test that consumes *part* of a shared fixture — different tests
reading different parts of one setup is what `setup` is for.

Fix by moving the test out of that setup's scope, or the fixture into a narrower `describe` around
the tests that use it.

**Known limitation:** a test can depend on a fixture without naming it — `setup` inserts rows that
the code under test then queries. This check cannot see that and will flag the test. Disable it for
those files; do not delete the setup.

### `UtcCalendarDate` (warning)

Flags a calendar date taken from the UTC clock — `Date.utc_today()`, or a `utc_now()` collapsed with
`to_date/1`. If the project's business day is a local timezone, that date is the previous day's for
the first hours of every local day.

Fix by deriving the date in the project's operating timezone, through whatever helper it already has
for that. The message names it when `local_date_call` is configured.

**Do not "fix" it by widening a comparison or adding a tolerance.** The value is wrong for two hours
a day, not imprecise, and a tolerance hides the next one. Equally, do not reach for
`# credo:disable-for-this-file` on a test file because the tests pass — they pass because you ran
them in the afternoon.

A report is worth verifying before acting on: the check reads one call, not what the date is for. A
genuinely UTC-keyed value — a UTC-partitioned object key, a retention cutoff defined in UTC, a
filename prefix that only has to be stable — is correct as written and wants
`# credo:disable-for-next-line`. What decides it is the other side of the comparison: if the date is
handed to something that resolves dates in a local zone, it is a defect.

### Layout checks (design, opt-in)

`ModuleLayout`, `TestLayout` and `UniqueModuleName` judge where a file sits and what its module is
called.

Fix a placement report with a `git mv` that keeps the module name, and move the module's test in the
same change. Do not rename the module to match where the file happens to be: other code, and
anything stored outside it (Oban job args, serialized terms, registered names), refers to it by name.

Fix a `UniqueModuleName` report by renaming, and before renaming search for the
name outside the code too. **Do not silence a layout report to finish a change** — the layout is the
convention the project opted into; if the check is wrong about it, say so.

### Query cost checks (warning/refactor, opt-in)

`AshActionInLoop`, `QueryWithoutBatchCallback`, `UnneededRequireAtomicFalse`, `MissingAtomicCallback`,
`DeepLoad` and `RollbackOnSuccess` report database work that multiplies with the rows. The Ash ones also read
the compiled project, so run `mix compile` before Credo, and a report on stale code is stale. They
are experimental and may change between patch releases.

Their reports are rarely wrong about what the code does (three of about 630 in two production
codebases), so the risk is the opposite one: a "fix" that batches work which has to stay one row at
a time. Before rewriting,
confirm that the collection really holds many rows and that no step depends on the one before it.
A reduce whose call takes the accumulator and returns the next one is already left alone. Locks
taken one by one in a fixed order, a per-row fallback after a bulk call failed, and a collection
bounded by a domain invariant are deliberate. Do not mark those with a `# credo:disable` comment:
name the function in the check's `allow` in `.credo.exs`, with the reason, and leave the code as it
is. An entry without a reason stops the run.

```elixir
{SephiaCredo.Checks.AshActionInLoop,
 allow: [{MyApp.Routes.UnassignDriver, :handle_routes, "A driver overlaps at most one route"}]}
```

`AshActionInLoop`, `PreloadInLoop` and `QueryWithoutBatchCallback` take `allow`; for
`QueryWithoutBatchCallback` the function is the callback the report is on (`:validate`, `:change`,
`:notify`).

- **`AshActionInLoop`** — a database call once per element of a loop, directly or through the
  module's own functions; the message names the call and the line it is reached from. Use the
  batched form it names: one read filtering `id in ^ids` then a map lookup, `Ash.bulk_create/4`,
  `Ash.bulk_update/4` (same input for every record) or `Ash.update_many/4` (each its own),
  `Ash.bulk_destroy/4`, `Oban.insert_all/2`. One insert per job is not reported for a worker that
  sets `unique`, since `insert_all` on Oban's Basic engine skips that check. Test code
  (`*_test.exs`, `test/support`) is not checked unless `include_tests: true` is set: creating
  fixtures one by one costs nothing worth saving, so do not batch a test's setup to please it.
- **`QueryWithoutBatchCallback`** — a validation, change or notifier that queries per record in a
  bulk action. Add `batch_validate/3` or `batch_change/3` doing the query once for the batch; move
  action hook work to `after_batch/3`; give a notifier a `load/2`. Transaction hooks have no batch
  form, so a change whose transaction hook does work is not reported, and neither is an insert of a
  job whose worker sets `unique`. A module is reported only when a bulk action can run it: a global
  change or validation, or one on an action the compiled project runs in bulk (primary, a signal
  listener, named in an `Ash.bulk_*`/`update_many` call, or a code interface handed anything not
  shown to be one record). So a report means a bulk path exists: find it before deciding the module
  is single-record only. If the caller handing a list is the mistake, fix the caller; if a context
  flag skips the query in bulk, name the callback in `allow` with that reason.
- **`MissingAtomicCallback`** — a change or validation on an update or destroy with no `atomic/3`.
  Try to make it atomic before anything else: an expression for a value the database can compute,
  `{:ok, change(changeset, opts, context)}` for a change that only adds an `after_action` hook
  reading the updated record, a failing condition and error for a validation. Do not wrap a change
  that reads `changeset.data`: on the atomic bulk path it does not hold the row. Only when it cannot
  be atomic, return `{:not_atomic, "the specific reason"}`; a stub with a vague reason defeats the
  point.
- **`UnneededRequireAtomicFalse`** — Ash builds the action atomically, so without
  `require_atomic? false` a bulk update is one statement instead of one per record. Removing it is
  not behaviour-neutral: on the atomic path Ash calls each change's `atomic/3` instead of
  `change/3`, and `changeset.data` does not hold the row as it was. Read every change on the action
  first; one that reads a previous value from `changeset.data` (the status an order moves from)
  needs that read as an expression in `atomic/3` before the option goes. If the message names a
  change whose hook the atomic path would skip, give that change the hook in `atomic/3` (or
  `after_batch/3`) first — otherwise removing the option silently stops the hook from running.
  Passing tests show the action still builds, not that it still behaves the same.
- **`DeepLoad`** — a load naming more than `max_relationships` relationships, each its own query.
  Find what each caller reads before trimming: a default load in `prepare build(load: ...)` is
  shared by every caller of the action. Where one value of a relationship is needed (a count, an
  existence check), an aggregate or expression calculation returns it in the main query. A load
  that needs every relationship it names is fine to keep; `max_relationships` is a budget. Never
  answer this check by reading the related records per record: that is the N+1 the load avoids.
- **`RollbackOnSuccess`** — a transaction that rolls back on its `{:ok, _}` path: a preview built
  by doing all the work. Load the state the writes would read once and compute the outcome in
  memory instead. Keep the rollback on the error path; that one is fine.
