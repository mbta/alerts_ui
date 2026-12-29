defmodule AlertsUIWeb.SandboxLive do
  @moduledoc """
  A page for experiments
  """

  use AlertsUIWeb, :live_view
  alias AlertsUI.SkateDetours.GetDetours
  alias AlertsUI.Alerts
  alias AlertsUI.Models.AlertLifecycle
  import AlertsUIWeb.DetoursMap

  @impl true
  def mount(_params, _session, socket) do
    detours = GetDetours.get_detours(true, true)

    alerts =
      Alerts.list_all_open()
      |> Enum.filter(fn alert ->
        alert.primary_service_type == "3" and alert.effect_name == "Detour"
      end)

    match_map = match_map(detours, alerts)

    {:ok,
     assign(socket, %{
       page_title: "Sandbox",
       detours: detours,
       match_map: match_map,
       active_detour: nil
     })}
  end

  @impl true
  def handle_event("click_detour", %{"id" => detour_id}, socket) do
    active_detour =
      socket.assigns.detours |> Enum.find(fn detour -> "#{detour.id}" == detour_id end)

    {:noreply, socket |> assign(active_detour: active_detour)}
  end

  def match_map(detours, alerts) do
    Enum.reduce(detours, %{}, fn detour, acc ->
      if is_nil(detour.missed_stops) do
        Map.put(acc, detour.id, %{status: "No match"})
      else
        alert_id = detour_matches_alert(detour, alerts)
        Map.put(acc, detour.id, alert_id)
      end
    end)
  end

  def detour_matches_alert(detour, alerts) do
    %{
      missed_stops: missed_stops,
      connection_points: connection_points,
      route_id: route_id,
      direction_id: direction_id
    } = detour

    matched =
      Enum.find_value(
        alerts,
        fn %{
             alert_id: alert_id,
             informed_entity: informed_entities,
             active_period_start: active_period_start
           } = _alert ->
          routes = Enum.map(informed_entities, fn ie -> ie.route_id end)
          directions = Enum.map(informed_entities, fn ie -> ie.direction_id end)

          route_match? = route_id in routes

          # does this only populate in the feed?
          alert_lifecycle = active_period_start |> AlertLifecycle.get_alert_lifecycle()

          direction_match? = direction_id in directions

          if route_match? and direction_match? do
            detour_stops = MapSet.new(missed_stops)
            alert_stops = MapSet.new(Enum.map(informed_entities, fn ie -> ie.stop_id end))

            connections_conflict? =
              not (MapSet.new(connection_points) |> MapSet.disjoint?(alert_stops))

            stop_overlap_count = detour_stops |> MapSet.intersection(alert_stops) |> MapSet.size()
            detour_stops_count = detour_stops |> MapSet.size()

            result =
              cond do
                connections_conflict? ->
                  %{status: "Mismatch", message: "Connection points conflict"}

                alert_lifecycle == :UPCOMING ->
                  %{status: "Mismatch", message: "Matching alert is upcoming"}

                stop_overlap_count == detour_stops_count ->
                  %{status: "Match", message: nil}

                stop_overlap_count > 0 ->
                  %{status: "Mismatch", message: "Stops do not overlap perfectly"}

                true ->
                  nil
              end

            if result do
              %{status: status, message: message} = result
              %{status: status, alert_id: alert_id, message: message}
            end
          end
        end
      )

    matched || %{status: "No match"}
  end

  # stylin'

  def match_class(status) do
    tag_class = "px-2 py-1 rounded-lg mr-2 "

    cond do
      status == "Match" -> tag_class <> "bg-mbta-green"
      status == "Mismatch" -> tag_class <> "bg-mbta-bus text-text-invert"
      status == "No match" -> tag_class <> "bg-mbta-red"
      true -> ""
    end
  end
end
