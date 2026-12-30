defmodule AlertsUIWeb.DetoursSandboxLive do
  @moduledoc """
  A page for experiments with bus detours
  """

  use AlertsUIWeb, :live_view

  alias AlertsUI.Alerts
  alias AlertsUI.Models.AlertLifecycle
  alias AlertsUI.SkateDetours.GetDetours
  import AlertsUIWeb.Map
  alias MBTAV3API.RoutePatterns.Repo, as: RoutePatterns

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

    active_detour = active_detour |> add_stop_coordinates() |> transform_route_segments()

    {:noreply, socket |> assign(active_detour: active_detour)}
  end

  # There are 4 types of route segments:
  # 1. before_detour and after_detour are "regular" service
  # 2. bypassed_segment is the part of the route that is not taken
  # 3. detour_segment is the new route that will be taken
  defp transform_route_segments(detour) do
    segments = detour.route_segments

    bypassed_features =
      Map.get(segments, :bypassed_segment, [])
      |> transform_segment_to_feature_collection("bypassed")

    detour_features =
      Map.get(segments, :detour_segment, []) |> transform_segment_to_feature_collection("detour")

    features =
      [:before_detour, :after_detour]
      |> Enum.map(fn segment_name ->
        lng_lats =
          Map.get(segments, segment_name)
          |> Enum.map(fn %{"lat" => lat, "lon" => lon} = _segment -> [lon, lat] end)

        geojson_feature(lng_lats, segment_name)
      end)
      |> geojson_feature_collection()

    Map.merge(detour, %{
      route_shape: features,
      bypassed_features: bypassed_features,
      detour_features: detour_features
    })
  end

  defp transform_segment_to_feature_collection(segment, name) do
    segment
    |> Enum.map(fn %{"lat" => lat, "lon" => lon} = _segment -> [lon, lat] end)
    |> geojson_feature(name)
    |> List.wrap()
    |> geojson_feature_collection()
  end

  defp add_stop_coordinates(detour) do
    route_patterns = get_route_patterns_of_detour(detour)
    # just choose the first route pattern for now
    selected_route_pattern = route_patterns |> hd()

    stops =
      selected_route_pattern.stops
      |> Enum.map(fn stop ->
        type =
          cond do
            stop.id in detour.missed_stops -> "skipped"
            stop.id in detour.connection_points -> "connecting"
            true -> "normal"
          end

        %{id: stop.id, name: stop.name, lng_lat: [stop.longitude, stop.latitude], type: type}
      end)

    Map.merge(detour, %{route_pattern: %{stops: stops}})
  end

  defp get_route_patterns_of_detour(detour) do
    opts = [include: "representative_trip.stops,route", direction_id: detour.direction_id]

    detour.route_id
    |> RoutePatterns.by_route_id(opts)
    |> Enum.reject(&String.contains?(&1.id, "Shuttle"))
  end

  defp geojson_feature(lng_lats, name) do
    %{
      "type" => "Feature",
      "properties" => %{"name" => name},
      "geometry" => %{
        "type" => "LineString",
        "coordinates" => lng_lats
      }
    }
  end

  defp geojson_feature_collection(features) do
    %{
      "type" => "FeatureCollection",
      "features" => features
    }
  end

  # Iterate through the detours and see if any of them 'match' an existing alert in a meaningful way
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
        fn %{informed_entity: informed_entities} = alert ->
          routes = Enum.map(informed_entities, fn ie -> ie.route_id end)
          directions = Enum.map(informed_entities, fn ie -> ie.direction_id end)

          route_match? = route_id in routes

          direction_match? = direction_id in directions

          if route_match? and direction_match? do
            overlap_status(
              missed_stops,
              connection_points,
              alert
            )
          end
        end
      )

    matched || %{status: "No match"}
  end

  defp overlap_status(missed_stops, connection_points, alert) do
    %{
      alert_id: alert_id,
      informed_entity: informed_entities,
      active_period_start: active_period_start,
      skate_detour_id: skate_detour_id
    } = alert

    detour_stops = MapSet.new(missed_stops)
    alert_stops = MapSet.new(Enum.map(informed_entities, fn ie -> ie.stop_id end))

    # does this only populate in the feed?
    alert_lifecycle = active_period_start |> AlertLifecycle.get_alert_lifecycle()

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
      %{status: status, alert_id: alert_id, message: message, skate_detour_id: skate_detour_id}
    end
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

  def marker_class(type) do
    cond do
      type == "skipped" -> "ring-mbta-red"
      type == "connecting" -> "ring-mbta-green"
      true -> "ring-primary"
    end
  end
end
