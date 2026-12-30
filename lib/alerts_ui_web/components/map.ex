defmodule AlertsUIWeb.Map do
  @moduledoc """
  A reusable map component that renders tiles based on the MBTA's tile server
  """
  use Phoenix.Component

  attr :id, :string, required: true
  attr :class, :string, default: "w-full h-96 rounded-lg overflow-hidden"
  attr :center, :list, default: [-71.0589, 42.3601]
  attr :zoom, :float, default: 11.0
  attr :tile_server_url, :string, default: "https://cdn.mbta.com"
  attr :scheme, :string, default: "xyz"
  attr :bounds, :list, default: nil

  slot :inner_block

  def map(assigns) do
    assigns = assign(assigns, :style, raster_style(assigns))

    ~H"""
    <MaplibreX.Components.map
      id={@id}
      center={@center}
      zoom={@zoom}
      class={@class}
      max_zoom={18}
      min_zoom={7}
      style={@style}
      bounds={@bounds}
    />
    <MaplibreX.Components.navigation_control id="nav" map_id={@id} position="top-left" />

    {render_slot(@inner_block)}
    """
  end

  # Based on Dotcom https://github.com/mbta/dotcom/blob/bdd6c7f895101c497306f32f002ea62009de3033/config/config.exs#L87
  # Doesn't currently work because we are blocked by CORS...
  defp raster_style(assigns) do
    %{
      "version" => 8,
      "sources" => %{
        "raster-tiles" => %{
          "type" => "raster",
          "tiles" => ["#{assigns.tile_server_url}/osm_tiles/{z}/{x}/{y}.png"],
          "tileSize" => 256,
          "scheme" => assigns.scheme,
          "attribution" =>
            "&copy; <a href=\"https://www.openstreetmap.org/copyright\">OpenStreetMap</a>"
        }
      },
      "layers" => [
        %{
          "id" => "mbta-tiles",
          "type" => "raster",
          "source" => "raster-tiles"
        }
      ]
    }
  end
end
