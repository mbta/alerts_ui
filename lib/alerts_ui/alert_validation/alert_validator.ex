defmodule AlertsUI.AlertValidation.AlertValidator do
  @moduledoc """
    Checks open alerts that have duration certainties of KNOWN or UNKNOWN against
    provided API url. If they have any routes, trips, stops, or facilities no
    longer present in the URL, the alert IDs are logged so Splunk can alert
    interested parties.
  """

  alias AlertsUI.Alerts
  alias AlertsUI.Models.Alert
  alias MBTAV3API.Schedules.Repo, as: SchedulesRepo
  alias MBTAV3API.Services.Repo, as: ServicesRepo
  alias MBTAV3API.Services.Service

  # the number of days before a service ends when we should notify that an alert has a
  # soon-to-be invalid trip id
  @notify_threshold_days 1

  @type invalid_alert_t :: %{
          alert_id: String.t(),
          invalid_routes: [String.t()],
          invalid_stops: [String.t()],
          invalid_trips: [String.t()],
          invalid_facilities: [String.t()]
        }

  @spec validate_trips_of_alerts(String.t(), String.t()) :: %{String.t() => [String.t()]}
  def validate_trips_of_alerts(
        base_url \\ Application.get_env(:alerts_ui, :api_url),
        api_key \\ Application.get_env(:alerts_ui, :api_key)
      ) do
    today = Date.utc_today()
    opts = [base_url: base_url, api_key: api_key]

    # Get all open alerts with trips, and make a dict of %{trip_id => [alert_ids]}
    trips_to_alerts =
      Alerts.list_all_open()
      |> Enum.map(fn alert ->
        %{
          alert_id: alert.alert_id,
          trip_ids: Alert.gather_trip_ids(alert)
        }
      end)
      |> Enum.reject(fn alert -> alert.trip_ids === [] end)
      # Rearrange to group by trip_ids -> alert_id
      |> Enum.reduce(%{}, fn %{alert_id: alert_id, trip_ids: trip_ids}, acc ->
        Enum.reduce(trip_ids, acc, fn trip_id, acc ->
          Map.update(acc, trip_id, [alert_id], &[alert_id | &1])
        end)
      end)

    # Query for all trip and service data
    trips = SchedulesRepo.trips_by_ids(Map.keys(trips_to_alerts), [], opts)
    services = ServicesRepo.by_ids(Enum.map(trips, fn t -> t.service_id end), [], opts)

    # Find the corresponding service's last service date and figure out if we should notify
    trips
    |> Enum.reduce(%{}, fn trip, acc ->
      service = Enum.find(services, fn service -> service.id === trip.service_id end)

      last_service_date = Service.last_service_date(service)

      notify? = Date.diff(last_service_date, today) <= @notify_threshold_days

      if notify? do
        Map.put(acc, trip.id, %{
          alert_ids: trips_to_alerts[trip.id] |> Enum.sort(),
          last_service_date: last_service_date
        })
      else
        acc
      end
    end)
  end

  @spec format_invalid_alerts([invalid_alert_t()], String.t()) :: String.t()
  # use to format a list of invalid alert structs for logging purposes
  def format_invalid_alerts(invalid_alerts, error_message_word, mode_word \\ "")
  def format_invalid_alerts([], _, _), do: "No invalid alerts found"

  def format_invalid_alerts(invalid_alerts, error_message_word, mode_word) do
    invalid_alert_info =
      Enum.map(invalid_alerts, fn invalid_alert ->
        entity_results =
          [
            format_entity_strings(invalid_alert.invalid_routes, "Routes"),
            format_entity_strings(invalid_alert.invalid_stops, "Stops"),
            format_entity_strings(invalid_alert.invalid_trips, "Trips"),
            format_entity_strings(invalid_alert.invalid_facilities, "Facilities")
          ]
          |> Enum.reject(&is_nil/1)

        "Alert #{invalid_alert.alert_id}:|" <> Enum.join(entity_results, "|")
      end)

    "SPLUNK: The following #{mode_word}alerts have entities that no longer exist in #{error_message_word} GTFS:|" <>
      Enum.join(invalid_alert_info, "||")
  end

  defp format_entity_strings([], _), do: nil

  defp format_entity_strings(items, category) do
    "#{category}: #{Enum.join(items, ", ")}"
  end
end
