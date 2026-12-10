defmodule SephiaCredo.Checks.StructComparisonOperator do
  @default_temporal_names [
    ~r/_(at|ats|on)$/,
    ~r/(^|_)(date|datetime)s?$/,
    ~r/(^|_)time$|^times$/,
    ~r/(^|_)deadlines?$/,
    ~r/(^|_)time_window_(start|end)s?$/
  ]

  use Credo.Check,
    base_priority: :high,
    category: :warning,
    param_defaults: [
      extra_modules: [],
      ordering: true,
      temporal_names: @default_temporal_names
    ],
    explanations: [
      check: """
      Comparison operators use Erlang term order on structs, which walks the
      fields in declaration order rather than comparing values.

          Decimal.new("1.0") == Decimal.new("1.00")   # false
          Decimal.new("1.5") > Decimal.new("2")       # true

      Use the module's own `compare/2` (or `Decimal.eq?/2`):

          Date.compare(a, b) == :lt
          DateTime.compare(a, b) in [:gt, :eq]

      `Enum.min/max/min_max/sort` and their `_by` variants compare the same
      way when given no sorter, and so do `Kernel.min/2` and `Kernel.max/2`.
      A `DateTime` compares its fields in key order, `day` before `month`, so
      1 December comes before 30 November:

          Enum.min([~U[2026-12-01 00:00:00Z], ~U[2026-11-30 00:00:00Z]])
          #=> ~U[2026-12-01 00:00:00Z]

      Pass the module as the sorter, which makes the call use its `compare/2`:

          Enum.min(times, DateTime, fn -> nil end)
          Enum.sort_by(orders, & &1.inserted_at, {:desc, DateTime})

      An ordering call is reported when the values it compares are visibly
      structs (a sigil, a struct literal, or a call that returns one, such as
      `DateTime.utc_now/0` or `Decimal.new/1`) or carry a temporal name
      (`temporal_names`), such as `& &1.inserted_at` or a list named `times`.
      The values are read from the `_by` mapper; otherwise from the nearest
      `Enum.map/2` before the call, or the start of its pipeline, passing over
      steps that keep the elements, such as `Enum.reject/2`. A call to one of
      the modules that returns something else, like `DateTime.diff/2`, is not
      a struct, and neither is a name such as `start_seconds`.

      Covers `Date`, `Time`, `DateTime`, `NaiveDateTime`, `Decimal` and
      `Version`; add your own with `extra_modules`.
      """,
      params: [
        extra_modules:
          "Further struct modules to track, as atoms or strings — `[Money, \"Cldr.Unit\"]`.",
        ordering:
          "Also check `Enum.min/max/min_max/sort`, their `_by` variants and `Kernel.min/max/2`.",
        temporal_names:
          "Regexes a field or variable name must match for an ordering call on its values to be reported without a struct in sight; `[]` turns the name heuristic off."
      ]
    ]

  alias Credo.Check.Params

  @ops [:<, :>, :<=, :>=, :==, :!=]

  @builtin_modules [
    [:Date],
    [:DateTime],
    [:NaiveDateTime],
    [:Time],
    [:Decimal],
    [:Version]
  ]

  @sigils [:sigil_D, :sigil_U, :sigil_N, :sigil_T]

  @struct_returning %{
    [:Date] =>
      ~w(new new! utc_today add shift from_iso8601! from_erl! from_gregorian_days beginning_of_month end_of_month beginning_of_week end_of_week convert!)a,
    [:Time] =>
      ~w(new new! utc_now add shift truncate from_iso8601! from_erl! from_seconds_after_midnight convert!)a,
    [:NaiveDateTime] =>
      ~w(new new! utc_now local_now add shift truncate from_iso8601! from_erl! from_gregorian_seconds beginning_of_day end_of_day convert!)a,
    [:DateTime] =>
      ~w(new new! utc_now now! add shift truncate from_iso8601! from_unix! from_naive! from_gregorian_seconds shift_zone! convert!)a,
    [:Decimal] =>
      ~w(new add sub mult div div_int rem round abs negate normalize from_float min max sqrt)a,
    [:Version] => ~w(parse!)a
  }

  @converted_returns %{
    to_date: [:Date],
    to_time: [:Time],
    to_naive: [:NaiveDateTime]
  }

  @extra_struct_returning ~w(new new! now now! utc_now parse! add sub shift truncate)a

  @plain_orderings [:min, :max, :min_max, :sort]
  @by_orderings [:min_by, :max_by, :min_max_by, :sort_by]

  @preserving_steps [
    :reject,
    :filter,
    :uniq,
    :uniq_by,
    :take,
    :drop,
    :take_while,
    :drop_while,
    :dedup,
    :dedup_by,
    :concat,
    :reverse,
    :slice,
    :shuffle,
    :sort,
    :sort_by
  ]

  @term_order_captures [:<=, :>=, :<, :>]

  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    extra = Params.get(params, :extra_modules, __MODULE__)
    extra_modules = Enum.map(extra, &normalize_module/1)

    ctx = %{
      modules: @builtin_modules ++ extra_modules,
      extra_modules: extra_modules,
      ordering: Params.get(params, :ordering, __MODULE__),
      temporal_names: Params.get(params, :temporal_names, __MODULE__)
    }

    case Credo.Code.ast(source_file) do
      {:ok, ast} -> find_issues(ast, issue_meta, ctx)
      {:error, _} -> []
    end
  end

  defp normalize_module(mod) when is_atom(mod) do
    mod |> Module.split() |> List.last() |> String.to_atom() |> List.wrap()
  end

  defp normalize_module(mod) when is_list(mod), do: mod

  defp normalize_module(mod) when is_binary(mod) do
    mod |> String.to_atom() |> List.wrap()
  end

  defp find_issues(ast, issue_meta, ctx) do
    {_ast, issues} = Macro.prewalk(ast, [], &visit(&1, &2, issue_meta, ctx))
    Enum.reverse(issues)
  end

  defp visit({op, meta, [left, right]} = node, acc, issue_meta, %{modules: modules})
       when op in @ops do
    flagged =
      if op in [:==, :!=] do
        strict_struct_value?(left, modules) and strict_struct_value?(right, modules)
      else
        detectable_struct?(left, modules) or detectable_struct?(right, modules)
      end

    if flagged do
      module_hint = pick_module_hint(left, right, modules)
      suggestion = suggestion_for(op, module_hint)

      issue =
        format_issue(
          issue_meta,
          message: "Avoid `#{op}` for struct comparison. Use `#{suggestion}` instead.",
          trigger: to_string(op),
          line_no: meta[:line]
        )

      {node, [issue | acc]}
    else
      {node, acc}
    end
  end

  defp visit({:|>, pipe_meta, [lhs, {call, meta, args}]} = node, acc, issue_meta, ctx)
       when ctx.ordering and is_list(args) do
    case ordering_call(call, [lhs | args]) do
      {:ok, kind, fun} ->
        acc = ordering_issues(kind, fun, [lhs | args], {meta, :piped}, acc, issue_meta, ctx)
        {{:|>, pipe_meta, [lhs, {call, meta, [:__piped__ | args]}]}, acc}

      :error ->
        {node, acc}
    end
  end

  defp visit({call, meta, [first | _] = args} = node, acc, issue_meta, ctx)
       when ctx.ordering and first != :__piped__ do
    case ordering_call(call, args) do
      {:ok, kind, fun} ->
        {node, ordering_issues(kind, fun, args, {meta, :direct}, acc, issue_meta, ctx)}

      :error ->
        {node, acc}
    end
  end

  defp visit(node, acc, _issue_meta, _ctx), do: {node, acc}

  defp ordering_call({:., _, [{:__aliases__, _, [:Enum]}, fun]}, [_ | _])
       when fun in @plain_orderings,
       do: {:ok, :plain, fun}

  defp ordering_call({:., _, [{:__aliases__, _, [:Enum]}, fun]}, [_, _ | _])
       when fun in @by_orderings,
       do: {:ok, :by, fun}

  defp ordering_call({:., _, [{:__aliases__, _, [:Kernel]}, fun]}, [_, _])
       when fun in [:min, :max],
       do: {:ok, :kernel, fun}

  defp ordering_call(fun, [_, _]) when fun in [:min, :max], do: {:ok, :kernel, fun}
  defp ordering_call(_call, _args), do: :error

  defp ordering_issues(:kernel, fun, [left, right], {meta, _form}, acc, issue_meta, ctx) do
    case strong_value_module(left, ctx) || strong_value_module(right, ctx) do
      nil ->
        acc

      mod ->
        name = Enum.join(mod, ".")

        issue =
          format_issue(
            issue_meta,
            message:
              "`#{fun}/2` compares `#{name}` values by term order, field by field rather " <>
                "than by value. Use `Enum.#{fun}([a, b], #{name})` instead.",
            trigger: to_string(fun),
            line_no: meta[:line]
          )

        [issue | acc]
    end
  end

  defp ordering_issues(kind, fun, [enum | rest], location, acc, issue_meta, ctx) do
    with {:ok, mapper, fix_args} <- missing_sorter(kind, fun, rest),
         {:ok, evidence} <- compared_evidence(kind, enum, mapper, ctx) do
      [ordering_issue(fun, enum, fix_args, evidence, location, issue_meta) | acc]
    else
      _ -> acc
    end
  end

  # The arguments after the enumerable, and how to rebuild them with the module
  # as sorter. `Enum.min(enum, fn -> nil end)` is the empty fallback, not a sorter.

  defp missing_sorter(:plain, :sort, []), do: {:ok, nil, &[&1]}
  defp missing_sorter(:plain, :sort, [:asc]), do: {:ok, nil, &[&1]}
  defp missing_sorter(:plain, :sort, [:desc]), do: {:ok, nil, &[{:desc, &1}]}

  defp missing_sorter(:plain, :sort, [sorter]) do
    case term_order_capture(sorter) do
      op when op in [:<=, :<] -> {:ok, nil, &[&1]}
      op when op in [:>=, :>] -> {:ok, nil, &[{:desc, &1}]}
      nil -> :error
    end
  end

  defp missing_sorter(:plain, _fun, []), do: {:ok, nil, &[&1]}

  defp missing_sorter(:plain, _fun, [arg]) do
    cond do
      zero_arity_fn?(arg) -> {:ok, nil, &[&1, arg]}
      op = term_order_capture(arg) -> {:ok, nil, &[min_max_sorter(op, &1)]}
      true -> :error
    end
  end

  defp missing_sorter(:plain, _fun, [sorter, fallback]) do
    case term_order_capture(sorter) do
      nil -> :error
      op -> {:ok, nil, &[min_max_sorter(op, &1), fallback]}
    end
  end

  defp missing_sorter(:by, :sort_by, [mapper]), do: {:ok, mapper, &[mapper, &1]}
  defp missing_sorter(:by, :sort_by, [mapper, :asc]), do: {:ok, mapper, &[mapper, &1]}

  defp missing_sorter(:by, :sort_by, [mapper, :desc]),
    do: {:ok, mapper, &[mapper, {:desc, &1}]}

  defp missing_sorter(:by, :sort_by, [mapper, sorter]) do
    case term_order_capture(sorter) do
      op when op in [:<=, :<] -> {:ok, mapper, &[mapper, &1]}
      op when op in [:>=, :>] -> {:ok, mapper, &[mapper, {:desc, &1}]}
      nil -> :error
    end
  end

  defp missing_sorter(:by, _fun, [mapper]), do: {:ok, mapper, &[mapper, &1]}

  defp missing_sorter(:by, _fun, [mapper, arg]) do
    cond do
      zero_arity_fn?(arg) -> {:ok, mapper, &[mapper, &1, arg]}
      op = term_order_capture(arg) -> {:ok, mapper, &[mapper, min_max_sorter(op, &1)]}
      true -> :error
    end
  end

  defp missing_sorter(:by, _fun, [mapper, sorter, fallback]) do
    case term_order_capture(sorter) do
      nil -> :error
      op -> {:ok, mapper, &[mapper, min_max_sorter(op, &1), fallback]}
    end
  end

  defp missing_sorter(_kind, _fun, _args), do: :error

  defp min_max_sorter(op, mod) when op in [:<=, :<], do: mod

  defp min_max_sorter(op, mod) when op in [:>=, :>] do
    quote do: &(unquote(mod).compare(&1, &2) != :lt)
  end

  defp zero_arity_fn?({:fn, _, [{:->, _, [[], _body]} | _]}), do: true
  defp zero_arity_fn?({:&, _, [{:/, _, [_fun, 0]}]}), do: true
  defp zero_arity_fn?(_), do: false

  defp term_order_capture({:&, _, [{:/, _, [{op, _, ctx}, 2]}]})
       when op in @term_order_captures and is_atom(ctx),
       do: op

  defp term_order_capture(_), do: nil

  # What the call compares: the `_by` mapper's result, or the elements of the
  # enumerable, followed back through the steps that keep them.

  defp compared_evidence(:by, _enum, mapper, ctx), do: mapper_evidence(mapper, ctx)
  defp compared_evidence(:plain, enum, nil, ctx), do: collection_evidence(enum, ctx)

  defp collection_evidence({:|>, _, [input, {call, _, args}]}, ctx) when is_list(args) do
    case step_evidence(call, [input | args], ctx) do
      :not_a_step -> :error
      result -> result
    end
  end

  defp collection_evidence({call, _, [_ | _] = args} = node, ctx) do
    case step_evidence(call, args, ctx) do
      :not_a_step -> head_evidence(node, ctx)
      result -> result
    end
  end

  defp collection_evidence(node, ctx), do: head_evidence(node, ctx)

  defp step_evidence({:., _, [{:__aliases__, _, [mod]}, :map]}, [_input, mapper], ctx)
       when mod in [:Enum, :Stream],
       do: mapper_evidence(mapper, ctx)

  defp step_evidence({:., _, [{:__aliases__, _, [mod]}, fun]}, [input | _], ctx)
       when mod in [:Enum, :Stream] and fun in @preserving_steps,
       do: collection_evidence(input, ctx)

  defp step_evidence({:., _, [{:__aliases__, _, [:List]}, :flatten]}, [input], ctx),
    do: collection_evidence(input, ctx)

  defp step_evidence({:., _, [{:__aliases__, _, [:Date]}, :range]}, [_, _ | _], _ctx),
    do: {:ok, {:strong, [:Date]}}

  defp step_evidence({:., _, [{:__aliases__, _, [mod]}, _fun]}, _args, _ctx)
       when mod in [:Enum, :Stream],
       do: :error

  defp step_evidence(_call, _args, _ctx), do: :not_a_step

  defp head_evidence(list, ctx) when is_list(list) do
    Enum.find_value(list, :error, &found(value_evidence(&1, %{}, ctx)))
  end

  defp head_evidence(node, ctx) do
    case name_of(node) do
      nil -> :error
      name -> name_evidence(name, ctx)
    end
  end

  defp mapper_evidence({:&, _, [{:/, _, [{{:., _, [_, _]}, _, _} = call, 1]}]}, ctx) do
    value_evidence(put_elem(call, 2, [{:_, [], nil}]), %{}, ctx)
  end

  defp mapper_evidence({:&, _, [body]}, ctx), do: value_evidence(body, %{}, ctx)

  defp mapper_evidence({:fn, _, clauses}, ctx) do
    Enum.find_value(clauses, :error, fn {:->, _, [params, body]} ->
      found(value_evidence(last_expression(body), bound_keys(params), ctx))
    end)
  end

  defp mapper_evidence(_mapper, _ctx), do: :error

  defp found({:ok, _} = evidence), do: evidence
  defp found(:error), do: nil

  defp last_expression({:__block__, _, [_ | _] = exprs}), do: List.last(exprs)
  defp last_expression(expr), do: expr

  defp bound_keys(params) do
    {_, keys} =
      Macro.prewalk(params, %{}, fn
        {:%{}, _, pairs} = node, keys when is_list(pairs) ->
          {node, Enum.reduce(pairs, keys, &collect_bound_key/2)}

        node, keys ->
          {node, keys}
      end)

    keys
  end

  defp collect_bound_key({key, {var, _, ctx}}, keys)
       when is_atom(key) and is_atom(var) and is_atom(ctx),
       do: Map.put(keys, var, Atom.to_string(key))

  defp collect_bound_key(_pair, keys), do: keys

  defp value_evidence(node, bound, ctx) do
    case strong_value_module(node, ctx) do
      nil -> Enum.find_value(value_names(node, bound), :error, &found(name_evidence(&1, ctx)))
      mod -> {:ok, {:strong, mod}}
    end
  end

  defp value_names({var, _, ctx} = node, bound) when is_atom(var) and is_atom(ctx) do
    Enum.reject([name_of(node), bound[var]], &is_nil/1)
  end

  defp value_names(node, _bound), do: List.wrap(name_of(node))

  defp name_of({var, _, ctx}) when is_atom(var) and is_atom(ctx) do
    name = Atom.to_string(var)
    if not String.starts_with?(name, "_"), do: name
  end

  defp name_of({{:., _, [receiver, field]}, meta, []}) when is_atom(field) do
    if meta[:no_parens] && not module_ref?(receiver), do: Atom.to_string(field)
  end

  defp name_of({{:., _, [Access, :get]}, _, [_receiver, key]}) when is_atom(key) do
    Atom.to_string(key)
  end

  defp name_of(_node), do: nil

  defp module_ref?({:__aliases__, _, _}), do: true
  defp module_ref?(atom) when is_atom(atom), do: true
  defp module_ref?(_), do: false

  defp name_evidence(name, %{temporal_names: patterns}) do
    if Enum.any?(patterns, &Regex.match?(&1, name)) do
      {:ok, {:named, name, name_module(name)}}
    else
      :error
    end
  end

  defp name_module(name) do
    if Regex.match?(~r/(^|_)dates?$|_on$/, name), do: [:Date], else: [:DateTime]
  end

  defp strong_value_module({sigil, _, _}, _ctx) when sigil in @sigils, do: sigil_module(sigil)

  defp strong_value_module({:%, _, [{:__aliases__, _, mod}, {:%{}, _, _}]}, ctx) do
    if mod in ctx.modules, do: mod
  end

  defp strong_value_module({:|>, _, [_input, call]}, ctx), do: strong_value_module(call, ctx)

  defp strong_value_module({{:., _, [{:__aliases__, _, mod}, fun]}, _, args}, ctx)
       when is_list(args) do
    struct_return(mod, fun, ctx)
  end

  defp strong_value_module(_node, _ctx), do: nil

  defp struct_return(mod, fun, ctx) do
    cond do
      mod in [[:DateTime], [:NaiveDateTime]] and is_map_key(@converted_returns, fun) ->
        @converted_returns[fun]

      fun in Map.get(@struct_returning, mod, []) ->
        mod

      mod in ctx.extra_modules and fun in @extra_struct_returning ->
        mod

      true ->
        nil
    end
  end

  defp ordering_issue(fun, enum, fix_args, evidence, {meta, form}, issue_meta) do
    mod = evidence_module(evidence)
    name = Enum.join(mod, ".")
    fix = fix_call(fun, enum, fix_args.({:__aliases__, [], mod}), form)

    compared =
      case evidence do
        {:strong, _} -> "`#{name}` values by term order,"
        {:named, value, _} -> "`#{value}` by term order; if those are `#{name}`s, that goes"
      end

    format_issue(
      issue_meta,
      message:
        "`Enum.#{fun}` without a sorter compares #{compared} field by field rather than " <>
          "by value. Use `#{fix}` instead.",
      trigger: "Enum.#{fun}",
      line_no: meta[:line]
    )
  end

  defp evidence_module({:strong, mod}), do: mod
  defp evidence_module({:named, _name, mod}), do: mod

  defp fix_call(fun, _enum, args, :piped) do
    "|> Enum.#{fun}(#{Enum.map_join(args, ", ", &short(&1, "..."))})"
  end

  defp fix_call(fun, enum, args, :direct) do
    rendered = [short(enum, "enumerable") | Enum.map(args, &short(&1, "..."))]
    "Enum.#{fun}(#{Enum.join(rendered, ", ")})"
  end

  defp short(node, placeholder) do
    text = Macro.to_string(node)
    if String.length(text) <= 40 and not String.contains?(text, "\n"), do: text, else: placeholder
  end

  defp detectable_struct?(node, modules) do
    sigil?(node) or struct_literal?(node, modules) or module_call?(node, modules)
  end

  defp strict_struct_value?(node, modules) do
    sigil?(node) or struct_literal?(node, modules)
  end

  defp sigil?({sigil, _m, _args}) when sigil in @sigils, do: true
  defp sigil?(_), do: false

  defp struct_literal?({:%, _m, [{:__aliases__, _, mod}, {:%{}, _, _}]}, modules) do
    mod in modules
  end

  defp struct_literal?(_, _), do: false

  defp module_call?({{:., _m, [{:__aliases__, _, mod}, _fun]}, _call_meta, _args}, modules) do
    mod in modules
  end

  defp module_call?(_, _), do: false

  defp pick_module_hint(left, right, modules) do
    module_for(left, modules) || module_for(right, modules) || [:Date]
  end

  defp module_for({sigil, _, _}, _modules) when sigil in @sigils, do: sigil_module(sigil)

  defp module_for({:%, _, [{:__aliases__, _, mod}, _]}, modules) do
    if mod in modules, do: mod, else: nil
  end

  defp module_for({{:., _, [{:__aliases__, _, mod}, _fun]}, _, _}, modules) do
    if mod in modules, do: mod, else: nil
  end

  defp module_for(_, _), do: nil

  defp sigil_module(:sigil_D), do: [:Date]
  defp sigil_module(:sigil_T), do: [:Time]
  defp sigil_module(:sigil_U), do: [:DateTime]
  defp sigil_module(:sigil_N), do: [:NaiveDateTime]

  defp suggestion_for(op, mod) do
    name = Enum.join(mod, ".")
    "#{name}.compare(a, b) #{compare_match(op)}"
  end

  defp compare_match(:==), do: "== :eq"
  defp compare_match(:!=), do: "!= :eq"
  defp compare_match(:<), do: "== :lt"
  defp compare_match(:>), do: "== :gt"
  defp compare_match(:<=), do: "in [:lt, :eq]"
  defp compare_match(:>=), do: "in [:gt, :eq]"
end
