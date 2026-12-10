defmodule SephiaCredo.Checks.StructComparisonOperatorTest do
  use Credo.Test.Case, async: true

  alias SephiaCredo.Checks.StructComparisonOperator

  describe "date/time sigils" do
    test "flags < with ~D sigil" do
      """
      defmodule Sample do
        def check(date) do
          date < ~D[2024-01-01]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "<"
      end)
    end

    test "flags > with ~U sigil" do
      """
      defmodule Sample do
        def check(dt) do
          dt > ~U[2024-01-01 00:00:00Z]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags <= with ~N sigil" do
      """
      defmodule Sample do
        def check(ndt) do
          ndt <= ~N[2024-01-01 00:00:00]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags >= with ~T sigil" do
      """
      defmodule Sample do
        def check(time) do
          time >= ~T[12:00:00]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags when sigil is on the left" do
      """
      defmodule Sample do
        def check(date) do
          ~D[2024-01-01] < date
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end
  end

  describe "Decimal" do
    test "flags < with Decimal.new/1" do
      ~S"""
      defmodule Sample do
        def check(d) do
          d < Decimal.new("1.5")
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags > with two Decimal calls" do
      ~S"""
      defmodule Sample do
        def check do
          Decimal.new("2") > Decimal.new("1.5")
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags == with two Decimal struct literals" do
      ~S"""
      defmodule Sample do
        def check do
          %Decimal{sign: 1, coef: 10, exp: -1} == %Decimal{sign: 1, coef: 100, exp: -2}
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "=="
      end)
    end

    test "does not flag == when only one side is a Decimal" do
      ~S"""
      defmodule Sample do
        def check(d) do
          d == Decimal.new("1.0")
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "Version" do
    test "flags < with Version.parse!/1" do
      ~S"""
      defmodule Sample do
        def check(v) do
          v < Version.parse!("1.0.0")
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags > with two %Version{} literals" do
      ~S"""
      defmodule Sample do
        def check do
          %Version{major: 1, minor: 10, patch: 0, pre: [], build: nil} >
            %Version{major: 1, minor: 9, patch: 0, pre: [], build: nil}
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end
  end

  describe "equality operator asymmetry" do
    test "flags == when both sides are datetime values" do
      ~S"""
      defmodule Sample do
        def check do
          %Date{year: 2024, month: 1, day: 1} == ~D[2024-01-01]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "=="
      end)
    end

    test "flags != when both sides are sigils" do
      """
      defmodule Sample do
        def check do
          ~U[2024-01-01 00:00:00Z] != ~U[2024-06-01 00:00:00Z]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "allows == with module call on one side (unknown return type)" do
      """
      defmodule Sample do
        def check do
          DateTime.utc_now() == ~U[2024-01-01 00:00:00Z]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows == with DateTime.to_date on one side" do
      """
      defmodule Sample do
        def check(dt) do
          DateTime.to_date(dt) == ~D[2024-01-01]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows == with variable and sigil" do
      """
      defmodule Sample do
        def check(date) do
          date == ~D[2024-01-01]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows == with field access and sigil" do
      """
      defmodule Sample do
        def check(result) do
          result.time == ~U[2025-01-01 14:00:00Z]
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "struct literals" do
    test "flags < with %Date{}" do
      ~S"""
      defmodule Sample do
        def check(a) do
          a < %Date{year: 2024, month: 1, day: 1}
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags > with %DateTime{}" do
      ~S"""
      defmodule Sample do
        def check(a) do
          %DateTime{year: 2024, month: 1, day: 1, hour: 0, minute: 0, second: 0} > a
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end
  end

  describe "module function calls" do
    test "flags < with Date.utc_today/0" do
      """
      defmodule Sample do
        def check(date) do
          date < Date.utc_today()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags > with DateTime.utc_now/0" do
      """
      defmodule Sample do
        def check(dt) do
          DateTime.utc_now() > dt
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags >= with Time.utc_now/0" do
      """
      defmodule Sample do
        def check(t) do
          Time.utc_now() >= t
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags <= with NaiveDateTime.local_now/0" do
      """
      defmodule Sample do
        def check(ndt) do
          ndt <= NaiveDateTime.local_now()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end
  end

  describe "no false positives" do
    test "allows < with plain variables" do
      """
      defmodule Sample do
        def check(a, b) do
          a < b
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows < with integers" do
      """
      defmodule Sample do
        def check(a) do
          a < 10
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows == with plain variables" do
      """
      defmodule Sample do
        def check(a, b) do
          a == b
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows non-datetime module calls with <" do
      """
      defmodule Sample do
        def check(a) do
          a < String.length("hello")
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows Date.compare/2 == :lt" do
      """
      defmodule Sample do
        def check(a, b) do
          Date.compare(a, b) == :lt
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows Decimal.compare/2" do
      """
      defmodule Sample do
        def check(a, b) do
          Decimal.compare(a, b) == :lt
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "extra_modules parameter" do
    test "flags < with a custom module via atom shorthand" do
      """
      defmodule Sample do
        def check(a) do
          a < Timex.now()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, extra_modules: [Timex])
      |> assert_issue()
    end

    test "flags struct literal with a custom module via list-of-atoms" do
      ~S"""
      defmodule Sample do
        def check(a) do
          a < %Money{amount: 1, currency: :USD}
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, extra_modules: [[:Money]])
      |> assert_issue()
    end

    test "flags with a module given as a string" do
      """
      defmodule Sample do
        def check(a) do
          a < Timex.now()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, extra_modules: ["Timex"])
      |> assert_issue()
    end

    test "does not flag custom module without the parameter" do
      """
      defmodule Sample do
        def check(a) do
          a < Timex.now()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "multiple issues" do
    test "flags multiple comparisons in the same module" do
      """
      defmodule Sample do
        def check(a, b) do
          a < ~D[2024-01-01] and b > Date.utc_today()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issues(fn issues ->
        assert length(issues) == 2
      end)
    end
  end

  describe "ordering without a sorter: Enum.min/max/min_max" do
    test "flags the ZELO-4878 shape: a list named times, piped, with an empty fallback" do
      ~S"""
      defmodule Sample do
        defp earliest(times), do: times |> Enum.reject(&is_nil/1) |> Enum.min(fn -> nil end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.min"
        assert issue.line_no == 2
        assert issue.message =~ "term order"
        assert issue.message =~ "`|> Enum.min(DateTime, fn -> nil end)`"
      end)
    end

    test "flags Enum.max/1 called directly and names the fix with the enumerable" do
      ~S"""
      defmodule Sample do
        def latest(times), do: Enum.max(times)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.max"
        assert issue.message =~ "`Enum.max(times, DateTime)`"
      end)
    end

    test "flags Enum.min/2 with an empty fallback called directly" do
      ~S"""
      defmodule Sample do
        def earliest(times), do: Enum.min(times, fn -> nil end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Enum.min(times, DateTime, fn -> nil end)`"
      end)
    end

    test "flags an empty fallback given as a 0-arity capture" do
      ~S"""
      defmodule Sample do
        def earliest(times), do: Enum.min(times, &default/0)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags Enum.min_max/1" do
      ~S"""
      defmodule Sample do
        def span(times), do: Enum.min_max(times)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.min_max"
      end)
    end

    test "flags &<=/2 as the sorter, which is term order too" do
      ~S"""
      defmodule Sample do
        def earliest(times), do: Enum.min(times, &<=/2, fn -> nil end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Enum.min(times, DateTime, fn -> nil end)`"
      end)
    end

    test "flags &>=/2 as the sorter and keeps its direction in the fix" do
      ~S"""
      defmodule Sample do
        def earliest(times), do: Enum.max(times, &>=/2)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "DateTime.compare(&1, &2) != :lt"
      end)
    end

    test "allows a module as the sorter" do
      ~S"""
      defmodule Sample do
        def earliest(times), do: Enum.min(times, DateTime)
        def latest(times), do: times |> Enum.max(DateTime, fn -> nil end)
        def span(times), do: Enum.min_max(times, DateTime)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows a function as the sorter" do
      ~S"""
      defmodule Sample do
        def earliest(times), do: Enum.min(times, &DateTime.before?/2)
        def latest(times), do: Enum.max(times, fn a, b -> DateTime.after?(a, b) end, fn -> nil end)
        def other(times, sorter), do: Enum.min(times, sorter)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "ordering without a sorter: Enum.sort" do
    test "flags Enum.sort/1" do
      ~S"""
      defmodule Sample do
        def ordered(dates), do: Enum.sort(dates)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.sort"
        assert issue.message =~ "`Enum.sort(dates, Date)`"
      end)
    end

    test "flags Enum.sort/2 with :asc" do
      ~S"""
      defmodule Sample do
        def ordered(dates), do: Enum.sort(dates, :asc)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Enum.sort(dates, Date)`"
      end)
    end

    test "flags Enum.sort/2 with :desc and suggests {:desc, Module}" do
      ~S"""
      defmodule Sample do
        def ordered(dates), do: Enum.sort(dates, :desc)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Enum.sort(dates, {:desc, Date})`"
      end)
    end

    test "flags Enum.sort/2 with &>=/2" do
      ~S"""
      defmodule Sample do
        def ordered(dates), do: dates |> Enum.sort(&>=/2)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`|> Enum.sort({:desc, Date})`"
      end)
    end

    test "allows a module, a {direction, module} tuple or a function as the sorter" do
      ~S"""
      defmodule Sample do
        def a(dates), do: Enum.sort(dates, Date)
        def b(dates), do: Enum.sort(dates, {:desc, Date})
        def c(dates), do: Enum.sort(dates, {:asc, Date})
        def d(dates), do: Enum.sort(dates, &(Date.compare(&1, &2) != :gt))
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "ordering without a sorter: _by variants" do
    test "flags Enum.sort_by/2 on a temporal field" do
      ~S"""
      defmodule Sample do
        def ordered(xs), do: Enum.sort_by(xs, & &1.inserted_at)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.sort_by"
        assert issue.message =~ "`inserted_at`"
        assert issue.message =~ "`Enum.sort_by(xs, & &1.inserted_at, DateTime)`"
      end)
    end

    test "flags Enum.sort_by/3 with :desc" do
      ~S"""
      defmodule Sample do
        def ordered(xs), do: xs |> Enum.sort_by(& &1.created_at, :desc)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`|> Enum.sort_by(& &1.created_at, {:desc, DateTime})`"
      end)
    end

    test "flags Enum.sort_by/3 with :asc" do
      ~S"""
      defmodule Sample do
        def ordered(xs), do: Enum.sort_by(xs, & &1.created_at, :asc)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "allows Enum.sort_by/3 with a module or {direction, module}" do
      ~S"""
      defmodule Sample do
        def a(xs), do: Enum.sort_by(xs, & &1.inserted_at, DateTime)
        def b(xs), do: Enum.sort_by(xs, & &1.inserted_at, {:desc, DateTime})
        def c(xs), do: Enum.sort_by(xs, & &1.inserted_at, &(DateTime.compare(&1, &2) != :gt))
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "flags Enum.min_by/2" do
      ~S"""
      defmodule Sample do
        def first(xs), do: Enum.min_by(xs, & &1.inserted_at)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.min_by"
        assert issue.message =~ "`Enum.min_by(xs, & &1.inserted_at, DateTime)`"
      end)
    end

    test "flags Enum.max_by/3 with an empty fallback" do
      ~S"""
      defmodule Sample do
        def last(xs), do: Enum.max_by(xs, & &1.inserted_at, fn -> nil end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Enum.max_by(xs, & &1.inserted_at, DateTime, fn -> nil end)`"
      end)
    end

    test "flags Enum.min_max_by/2 with an fn mapper" do
      ~S"""
      defmodule Sample do
        def span(orders), do: Enum.min_max_by(orders, fn o -> o.time_window_start end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "Enum.min_max_by"
      end)
    end

    test "flags Enum.min_by/4 with &<=/2 as the sorter" do
      ~S"""
      defmodule Sample do
        def first(xs), do: Enum.min_by(xs, & &1.inserted_at, &<=/2, fn -> nil end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "allows Enum.min_by/3 and /4 with a module sorter" do
      ~S"""
      defmodule Sample do
        def a(xs), do: Enum.min_by(xs, & &1.inserted_at, DateTime)
        def b(xs), do: Enum.max_by(xs, & &1.inserted_at, DateTime, fn -> nil end)
        def c(xs), do: xs |> Enum.min_max_by(& &1.inserted_at, DateTime)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "allows a mapper whose result is not a struct" do
      ~S"""
      defmodule Sample do
        def a(xs), do: Enum.sort_by(xs, & &1.name)
        def b(xs), do: Enum.max_by(xs, &length/1)
        def c(xs), do: Enum.min_by(xs, fn {_id, cost} -> cost end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "ordering: strong evidence" do
    test "flags a list literal of sigils" do
      ~S"""
      defmodule Sample do
        def first, do: Enum.min([~U[2026-12-01 00:00:00Z], ~U[2026-11-30 00:00:00Z]])
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`DateTime` values"
      end)
    end

    test "flags a list literal of struct literals" do
      ~S"""
      defmodule Sample do
        def first(a), do: Enum.max([%Decimal{sign: 1, coef: 1, exp: 0}, a])
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "Decimal"
      end)
    end

    test "flags a mapper that returns a struct from a tracked module" do
      ~S"""
      defmodule Sample do
        def last(xs), do: xs |> Enum.map(&DateTime.shift(&1, hour: 1)) |> Enum.max()
        def biggest(xs), do: xs |> Enum.map(&Decimal.new/1) |> Enum.max()
        def newest(xs), do: Enum.max_by(xs, &Version.parse!(&1.version))
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issues(fn issues ->
        assert length(issues) == 3
      end)
    end

    test "names the module a conversion returns" do
      ~S"""
      defmodule Sample do
        def last(xs), do: xs |> Enum.map(&DateTime.to_date/1) |> Enum.max()
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`|> Enum.max(Date)`"
      end)
    end

    test "flags a Date.range at the head of the pipeline" do
      ~S"""
      defmodule Sample do
        def last(a, b), do: Date.range(a, b) |> Enum.filter(&weekday?/1) |> Enum.max()
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Date` values"
      end)
    end

    test "flags a struct-returning call of an extra module" do
      ~S"""
      defmodule Sample do
        def biggest(xs), do: xs |> Enum.map(&Money.new(&1, :EUR)) |> Enum.max()
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, extra_modules: [Money])
      |> assert_issue(fn issue ->
        assert issue.message =~ "`|> Enum.max(Money)`"
      end)
    end

    test "does not count a tracked module's call that returns no struct" do
      ~S"""
      defmodule Sample do
        def promised_end_seconds(%{orders: orders}, departure_time) do
          orders
          |> Enum.map(& &1.time_window_end)
          |> Enum.reject(&is_nil/1)
          |> Enum.map(&DateTime.diff(&1, departure_time))
          |> Enum.max(fn -> nil end)
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "does not count a tracked module's call that returns no struct in a _by mapper" do
      ~S"""
      defmodule Sample do
        defp nearest_event_index(candidates) do
          {_event, idx} =
            Enum.min_by(candidates, fn {%{occurred_at: at}, _idx} ->
              NaiveDateTime.to_gregorian_seconds(at)
            end)

          idx
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "ordering: the name heuristic" do
    test "flags a field access in an Enum.map before the call" do
      ~S"""
      defmodule Sample do
        def first(orders) do
          orders
          |> Enum.map(& &1.time_window_start)
          |> Enum.reject(&is_nil/1)
          |> Enum.uniq()
          |> Enum.min()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`time_window_start`"
      end)
    end

    test "flags a nested, unpiped pipeline" do
      ~S"""
      defmodule Sample do
        def last(orders), do: Enum.max(Enum.reject(Enum.map(orders, & &1.inserted_at), &is_nil/1))
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue()
    end

    test "flags a variable destructured from a temporal key" do
      ~S"""
      defmodule Sample do
        def nearest(candidates), do: Enum.min_by(candidates, fn {%{occurred_at: at}, _} -> at end)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`occurred_at`"
      end)
    end

    test "flags an Access lookup of a temporal key" do
      ~S"""
      defmodule Sample do
        def first(xs), do: Enum.min_by(xs, & &1[:due_date])
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.message =~ "`Date`"
      end)
    end

    test "suggests Date for date-like names and DateTime otherwise" do
      ~S"""
      defmodule Sample do
        def a(xs), do: Enum.max_by(xs, & &1.delivery_date)
        def b(xs), do: Enum.max_by(xs, & &1.published_on)
        def c(xs), do: Enum.max_by(xs, & &1.deadline)
        def d(xs), do: Enum.max_by(xs, & &1.start_time)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issues(fn issues ->
        assert Enum.map(issues, &(&1.message =~ "{:desc, Date}" or &1.message =~ ", Date)")) ==
                 [true, true, false, false]
      end)
    end

    test "flags each default temporal name" do
      for name <- ~w(inserted_at published_on due_date start_time end_datetime date time datetime
                     deadline time_window_end times dates datetimes deadlines updated_ats) do
        """
        defmodule Sample do
          def first(#{name}), do: Enum.min(#{name})
        end
        """
        |> to_source_file()
        |> run_check(StructComparisonOperator)
        |> assert_issue()
      end
    end

    test "allows names of integer units and generic bounds" do
      for name <- ~w(start_s duration_ms start_seconds wait_minutes shift_hours lead_days
                     started_unix stop_count stop_index from to start stop start_times cost) do
        """
        defmodule Sample do
          def first(xs), do: Enum.min_by(xs, & &1.#{name})
          def second(#{name}), do: Enum.min(#{name})
        end
        """
        |> to_source_file()
        |> run_check(StructComparisonOperator)
        |> refute_issues()
      end
    end

    test "allows Zelo's overlap run, which sorts minutes in fields named from and to" do
      ~S"""
      defmodule Sample do
        defp starts(jobs), do: jobs |> Enum.map(& &1.from) |> Enum.uniq() |> Enum.sort()

        defp run(jobs, start, hop) do
          jobs
          |> Enum.sort_by(& &1.to)
          |> next(start, start, hop, [])
        end

        defp continue(pending, clock) do
          pending |> Enum.map(& &1.from) |> Enum.min()
        end
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "stops at a step that changes the elements" do
      ~S"""
      defmodule Sample do
        def a(xs), do: xs |> Enum.flat_map(& &1.inserted_ats) |> Enum.max()
        def b(times), do: times |> Enum.with_index() |> Enum.max()
        def c(times), do: times |> Enum.map(&DateTime.to_unix/1) |> Enum.max()
        def d(xs), do: xs |> Enum.map(& &1.inserted_at) |> Enum.map(&elem(&1, 0)) |> Enum.max()
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end

    test "is off with temporal_names: []" do
      ~S"""
      defmodule Sample do
        def a(times), do: Enum.min(times)
        def b(xs), do: Enum.sort_by(xs, & &1.inserted_at)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, temporal_names: [])
      |> refute_issues()
    end

    test "takes custom temporal_names" do
      ~S"""
      defmodule Sample do
        def a(xs), do: Enum.sort_by(xs, & &1.moment)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, temporal_names: [~r/^moment$/])
      |> assert_issue()
    end
  end

  describe "ordering: Kernel.min/2 and Kernel.max/2" do
    test "flags max/2 with a sigil" do
      ~S"""
      defmodule Sample do
        def clamp(date), do: max(date, ~D[2026-01-01])
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issue(fn issue ->
        assert issue.trigger == "max"
        assert issue.message =~ "`Enum.max([a, b], Date)`"
      end)
    end

    test "flags min/2 with a struct-returning call, Kernel-qualified or piped" do
      ~S"""
      defmodule Sample do
        def a(deadline), do: min(DateTime.utc_now(), deadline)
        def b(deadline), do: Kernel.min(deadline, DateTime.utc_now())
        def c(deadline), do: deadline |> min(~U[2026-01-01 00:00:00Z])
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> assert_issues(fn issues ->
        assert length(issues) == 3
      end)
    end

    test "allows min/max on a tracked call that returns no struct" do
      ~S"""
      defmodule Sample do
        def wait(a, b), do: max(DateTime.diff(a, b), 0)
        def plain(a, b), do: min(a, b)
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator)
      |> refute_issues()
    end
  end

  describe "ordering parameter" do
    test "ordering: false turns the ordering checks off" do
      ~S"""
      defmodule Sample do
        def a(times), do: Enum.min(times)
        def b, do: max(~D[2026-01-01], ~D[2026-02-01])
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, ordering: false)
      |> refute_issues()
    end

    test "ordering: false keeps the operator check" do
      ~S"""
      defmodule Sample do
        def a(date), do: date < ~D[2026-01-01]
      end
      """
      |> to_source_file()
      |> run_check(StructComparisonOperator, ordering: false)
      |> assert_issue()
    end
  end
end
