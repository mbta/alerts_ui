defmodule AlertsUIWeb.DetoursMap do
  use Phoenix.Component
  import MaplibreX.Components

  attr :id, :string, required: true
  attr :class, :string, default: "w-full h-96 rounded-lg overflow-hidden"
  attr :center, :list, default: [-71.0589, 42.3601]
  attr :zoom, :float, default: 11.0
  attr :style, :string, default: "https://demotiles.maplibre.org/style.json"
  attr :events, :list, default: []
  attr :show_nav, :boolean, default: true

  slot :inner_block

  def detours_map(assigns) do
    ~H"""
    <.map
      id={@id}
      center={@center}
      zoom={@zoom}
      class="h-96 w-full"
      style={@style}
      events={@events}
    />
    <.navigation_control id="nav" map_id={@id} position="top-left" />

    <.marker
      id="1"
      map_id={@id}
      lng_lat={[-71.0589, 42.3601]}
      color="#22d3ee"
      popup_text="Boston"
    />

    <%!-- <.marker
      :for={city <- @cities}
      id={city.id}
      map_id="map"
      lng_lat={city.coords}
      color="#22d3ee"
      popup_text={city.name}
    /> --%>
    """
  end

  # The map pushes only the events its `events` attribute names.
  def handle_event("map:moved", %{"center" => center, "zoom" => zoom}, socket) do
    {:noreply, assign(socket, center: center, zoom: zoom)}
  end
end
