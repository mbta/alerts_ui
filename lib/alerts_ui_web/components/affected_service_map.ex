defmodule AlertsUIWeb.AffectedServiceMap do
  @moduledoc """
  A map for rendering affected service
  """
  use Phoenix.Component
  import AlertsUIWeb.Map

  attr :id, :string, default: "affected_service_map"
  attr :selections, :map, default: %{}
  attr :selected_stops, :list, default: []

  def affected_service_map(assigns) do
    available_stops =
      Map.get(assigns.selections, :available_stops, [])
      |> Enum.map(fn stop ->
        selected? = stop.id in assigns.selected_stops

        Map.merge(stop, %{selected?: selected?})
      end)
      |> Enum.uniq_by(fn stop -> stop.id end)

    bounds = get_bounds(Enum.map(available_stops, fn stop -> [stop.longitude, stop.latitude] end))

    assigns = assign(assigns, %{available_stops: available_stops, bounds: bounds})

    ~H"""
    <.map id={@id} class="h-full min-h-96 min-w-48 text-text-invert" bounds={@bounds}>
      <MaplibreX.Components.marker
        :for={stop <- @available_stops}
        id={"stop-#{stop.id}"}
        map_id={@id}
        lng_lat={[stop.longitude, stop.latitude]}
        popup_text={stop.name}
      >
        <span
          class="relative block size-2 cursor-pointer"
          style="color: white;"
        >
          <span class={[
            "absolute inset-0 rounded-full bg-current ring-2",
            marker_style(stop.selected?)
          ]} />
        </span>
      </MaplibreX.Components.marker>
    </.map>
    """
  end

  defp marker_style(selected?) do
    if selected? do
      "ring-mbta-red"
    else
      "ring-primary"
    end
  end

  defp get_bounds([]) do
    nil
  end

  defp get_bounds(lng_lats) do
    latitudes = lng_lats |> Enum.map(fn [_lng, lat] = _lng_lat -> lat end)
    longitudes = lng_lats |> Enum.map(fn [lng, _lat] = _lng_lat -> lng end)

    south = Enum.min(latitudes)
    west = Enum.min(longitudes)
    north = Enum.max(latitudes)
    east = Enum.max(longitudes)

    buffer_lon = 0.1 * (east - west)
    buffer_lat = 0.1 * (north - south)

    [
      [west - buffer_lon, south - buffer_lat],
      [east + buffer_lon, north + buffer_lat]
    ]
  end
end
