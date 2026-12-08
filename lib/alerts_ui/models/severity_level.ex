defmodule AlertsUI.Models.SeverityLevel do
  @moduledoc """
    Atoms to be used in the severity level field of Alerts.
  """
  alias MBTAV3API.Routes.Route

  @doc """
  Returns list of atoms allowed in severity level field of alert

  ## Examples
      iex> is_list(AlertsUI.Models.SeverityLevel.severity_levels)
      true
  """
  def severity_levels,
    do: [
      :UNKNOWN_SEVERITY,
      :INFO,
      :WARNING,
      :SEVERE
    ]

  @doc """
  Returns severity level given an integer, route type, and effect name.

  ## Examples
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(nil, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(0, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(1, 1, "delay")
      :INFO
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(2, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(3, 1, "delay")
      :WARNING
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(10, 1, "delay")
      :SEVERE
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(1, 2, "delay")
      :INFO
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(4, 2, "delay")
      :WARNING
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(6, 2, "delay")
      :SEVERE
      iex> AlertsUI.Models.SeverityLevel.severity_level_by_severity(10, 2, "delay")
      :SEVERE
  """
  @spec severity_level_by_severity(integer(), Route.type_int(), String.t()) :: atom() | nil
  def severity_level_by_severity(severity, route_type, effect_name)

  def severity_level_by_severity(severity, route_type, effect_name) do
    case get_severity_tuple(severity, route_type, effect_name) do
      {_, _, level} -> level
      _ -> nil
    end
  end

  @doc """
  Returns severity description given an integer, route type, and effect name

  ## Examples
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(nil, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(0, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(1, 1, "delay")
      "information"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(2, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(3, 1, "delay")
      "about 10 minutes"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(4, 1, "delay")
      "about 15 minutes"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(5, 1, "delay")
      "about 20 minutes"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(6, 1, "delay")
      "about 25 minutes"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(7, 1, "delay")
      "about 30 minutes"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(8, 1, "delay")
      "more than 30 minutes"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(9, 1, "delay")
      "more than 1 hour"
      iex> AlertsUI.Models.SeverityLevel.severity_description_by_severity(10, 1, "delay")
      "High priority (deliver to T-Alert subscribers immediately)"
  """
  @spec severity_description_by_severity(integer(), Route.type_int(), String.t()) ::
          String.t() | nil
  def severity_description_by_severity(severity, route_type, effect_name) do
    case get_severity_tuple(severity, route_type, effect_name) do
      {description, _, _} -> description
      _ -> nil
    end
  end

  @doc """
  Returns severity string given an integer, route type, and effect name

  ## Examples
      iex> AlertsUI.Models.SeverityLevel.severity_string_by_severity(nil, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_string_by_severity(0, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_string_by_severity(1, 1, "delay")
      "(1 - INFO)"
      iex> AlertsUI.Models.SeverityLevel.severity_string_by_severity(2, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.severity_string_by_severity(3, 1, "delay")
      "(3 - WARNING)"
      iex> AlertsUI.Models.SeverityLevel.severity_string_by_severity(10, 1, "delay")
      "(10 - SEVERE)"
  """
  @spec severity_string_by_severity(integer(), Route.type_int(), String.t()) :: String.t() | nil
  def severity_string_by_severity(severity, route_type, effect_name) do
    case get_severity_tuple(severity, route_type, effect_name) do
      {_, _, level} -> "(#{severity} - #{Atom.to_string(level)})"
      _ -> nil
    end
  end

  @type severity_description :: String.t()
  @type severity :: integer()
  @type severity_level() :: atom
  @type severity_tuple ::
          {severity_description :: severity_description(), severity :: severity(),
           severity_level :: severity_level()}

  @doc """
  Returns list of severity tuples based on route type and effect name
  Commuter Rail delays get a different list of severities than everything else.

  ## Examples
      iex> is_list(AlertsUI.Models.SeverityLevel.severity_tuples(1, "delay"))
      true
      iex> is_list(AlertsUI.Models.SeverityLevel.severity_tuples(2, "delay"))
      true
      iex> AlertsUI.Models.SeverityLevel.severity_tuples(2, "delay") == AlertsUI.Models.SeverityLevel.severity_tuples(1, "delay")
      false
  """

  @spec severity_tuples(Route.type_int(), String.t()) :: [severity_tuple()]
  def severity_tuples(2, effect_name) when effect_name in ["delay", "Delay"] do
    cr_delay_severity_tuples()
  end

  def severity_tuples(_route, _effect) do
    default_severity_tuples()
  end

  @spec default_severity_tuples() :: [severity_tuple()]
  def default_severity_tuples do
    [
      {"information", 1, :INFO},
      {"about 10 minutes", 3, :WARNING},
      {"about 15 minutes", 4, :WARNING},
      {"about 20 minutes", 5, :WARNING},
      {"about 25 minutes", 6, :SEVERE},
      {"about 30 minutes", 7, :SEVERE},
      {"more than 30 minutes", 8, :SEVERE},
      {"more than 1 hour", 9, :SEVERE},
      {"High priority (deliver to T-Alert subscribers immediately)", 10, :SEVERE}
    ]
  end

  @spec cr_delay_severity_tuples() :: [severity_tuple()]
  def cr_delay_severity_tuples do
    [
      {"5 - 15 minutes", 4, :WARNING},
      {"10 - 20 minutes", 5, :WARNING},
      {"15 - 25 minutes", 6, :SEVERE},
      {"20 - 30 minutes", 7, :SEVERE},
      {"more than 30 minutes", 8, :SEVERE},
      {"more than 1 hour", 9, :SEVERE}
    ]
  end

  @doc """
  Returns the proper severity tuple given an integer, route_type, and effect_name.
  If it is a Commuter Rail delay, returns the corresponding severity from the CR list instead.
  If a corresponding entry is not found that way, resorts to the default list.

  ## Examples
      iex> AlertsUI.Models.SeverityLevel.get_severity_tuple(nil, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.get_severity_tuple(0, 1, "delay")
      nil
      iex> AlertsUI.Models.SeverityLevel.get_severity_tuple(1, 1, "delay")
      {"information", 1, :INFO}
      iex> AlertsUI.Models.SeverityLevel.get_severity_tuple(1, 2, "delay")
      {"information", 1, :INFO}
      iex> AlertsUI.Models.SeverityLevel.get_severity_tuple(4, 1, "delay")
      {"about 15 minutes", 4, :WARNING}
      iex> AlertsUI.Models.SeverityLevel.get_severity_tuple(4, 2, "delay")
      {"5 - 15 minutes", 4, :WARNING}

  """
  def get_severity_tuple(code, route_type, effect_name) do
    is_cr_delay? = route_type in [2, "2"] && effect_name in ["delay", "Delay"]

    # Try to use the CR specific tuples, but if they don't match, then fall back to the defaults
    (is_cr_delay? && find_severity_tuple_from_code(code, cr_delay_severity_tuples())) ||
      find_severity_tuple_from_code(code, default_severity_tuples())
  end

  defp find_severity_tuple_from_code(code, tuples) do
    Enum.find_value(tuples, fn
      {description, ^code, level} -> {description, code, level}
      _ -> nil
    end)
  end
end
