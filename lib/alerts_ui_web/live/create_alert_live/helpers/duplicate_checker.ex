defmodule AlertsUIWeb.CreateAlertLive.Helpers.DuplicateChecker do
  @moduledoc """
  Checks a newly created alert against open alerts
  to find duplicates. If duplicates are found, returns
  a list with their IDs, else, empty list.
  """
  import Ecto.Query
  alias AlertsUI.Alerts
  alias AlertsUI.Models.Alert
  alias AlertsUI.Repo

  @spec get_duplicates(Alert.t() | String.t()) :: [String.t()]
  def get_duplicates(%Alert{primary_service_type: "access"} = alert_to_check) do
    # alerts are included if they have any Facility IDs in common with alert to check
    get_relevant_open_alerts_query(alert_to_check)
    |> Repo.all()
    |> Enum.filter(&alerts_overlap?(&1, alert_to_check))
    |> Enum.reject(fn open_alert ->
      facilities_to_check = alert_to_check |> Alert.gather_facility_ids() |> MapSet.new()
      open_alert_facilities = open_alert |> Alert.gather_facility_ids() |> MapSet.new()
      # reject alert as duplicate if the facility sets are completely different
      MapSet.disjoint?(facilities_to_check, open_alert_facilities)
    end)
    |> Enum.map(& &1.alert_id)
  end

  def get_duplicates(%Alert{primary_service_type: "3", effect_detail: "DELAY"} = alert_to_check) do
    # alerts are included if they have any Route IDs in common with alert to check
    get_relevant_open_alerts_query(alert_to_check)
    |> where(effect_detail: "DELAY")
    |> Repo.all()
    |> Enum.filter(&alerts_overlap?(&1, alert_to_check))
    |> Enum.reject(fn open_alert ->
      routes_to_check = alert_to_check |> Alert.gather_route_ids() |> MapSet.new()
      open_alert_routes = open_alert |> Alert.gather_route_ids() |> MapSet.new()
      # reject alert as duplicate if the route sets are completely different
      MapSet.disjoint?(routes_to_check, open_alert_routes)
    end)
    |> Enum.map(& &1.alert_id)
  end

  def get_duplicates(%Alert{primary_service_type: "3", effect_detail: "DETOUR"} = alert_to_check) do
    # alerts are included if all are true:
    # - the route is the same
    # - at least one direction in common
    # - at least one missed stop in common
    get_relevant_open_alerts_query(alert_to_check)
    |> where(effect_detail: "DETOUR")
    |> Repo.all()
    |> Enum.filter(fn open_alert ->
      route_to_check = alert_to_check |> Alert.gather_route_ids() |> hd
      open_alert_route = open_alert |> Alert.gather_route_ids() |> hd

      direction_to_check =
        Alert.get_original_ids(alert_to_check.original_direction_selections) |> hd

      open_alert_direction =
        Alert.get_original_ids(open_alert.original_direction_selections) |> hd

      stops_to_check = alert_to_check |> Alert.gather_stop_ids() |> MapSet.new()
      open_alert_stops = open_alert |> Alert.gather_stop_ids() |> MapSet.new()

      with true <- route_to_check == open_alert_route,
           true <- alerts_overlap?(open_alert, alert_to_check),
           true <-
             "default" in [direction_to_check, open_alert_direction] or
               direction_to_check == open_alert_direction,
           true <- MapSet.intersection(stops_to_check, open_alert_stops) |> MapSet.size() > 0 do
        true
      else
        false -> false
      end
    end)
    |> Enum.map(& &1.alert_id)
  end

  def get_duplicates(alert_id) when is_binary(alert_id) do
    alert_id
    |> Alerts.get_by_alert_id()
    |> get_duplicates
  end

  def get_duplicates(_), do: []

  defp get_relevant_open_alerts_query(alert_to_check) do
    from(
      a in Alert,
      where: is_nil(a.closed_timestamp),
      where: a.primary_service_type == ^alert_to_check.primary_service_type,
      where: not (a.alert_id == ^alert_to_check.alert_id),
      select: [
        :alert_id,
        :active_period_start,
        :active_period_end,
        :original_facility_selections,
        :original_route_selections,
        :original_stop_selections,
        :original_direction_selections
      ],
      order_by: [asc: a.alert_id]
    )
  end

  defp alerts_overlap?(open_alert, alert_to_check) do
    # alert active periods overlap if:
    # - alert 1 has an active period start before the active period end of alert 2 (or end of alert 2 is nil)
    # - alert 1 has an active period end after the active period start of alert 1 (or end of alert 1 is nil)
    check_start_before_end(alert_to_check.active_period_start, open_alert.active_period_end) and
      check_end_after_start(alert_to_check.active_period_end, open_alert.active_period_start)
  end

  defp check_start_before_end(_start, nil), do: true

  defp check_start_before_end(check_start, open_alert_end) do
    DateTime.compare(check_start, open_alert_end) in [:lt, :eq]
  end

  defp check_end_after_start(nil, _start), do: true

  defp check_end_after_start(check_end, open_alert_start) do
    DateTime.compare(check_end, open_alert_start) in [:gt, :eq]
  end
end
