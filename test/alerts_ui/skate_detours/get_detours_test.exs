defmodule AlertsUI.SkateDetours.GetDetoursTest do
  @moduledoc false
  use AlertsUI.DataCase
  import Mock

  alias AlertsUI.SkateDetours.{GetDetours, ReadLocal}

  describe "get_detours\0" do
    test "detours are empty" do
      with_mock(ReadLocal, [], read: fn -> {:ok, ""} end) do
        data = GetDetours.get_detours()
        assert data == []
      end
    end

    test "detours are {}" do
      with_mock(ReadLocal, [], read: fn -> {:ok, "{}"} end) do
        data = GetDetours.get_detours()
        assert data == []
      end
    end

    test "parses non-text detours from file" do
      data = GetDetours.get_detours()
      assert length(data) == 9

      assert %AlertsUI.Models.SkateDetour{
               id: 7,
               route_id: "1",
               reason: "Drawbridge being raised",
               nearest_intersection: "Massachusetts Avenue & Western Avenue",
               estimated_duration: "2026-04-14",
               activated_at: ~U[2026-04-06 18:44:19Z],
               updated_at: ~U[2026-04-09 13:37:59Z],
               autoclose_on: nil,
               direction_id: 1,
               missed_stops: ["72"],
               route_segments: nil,
               connection_points: ["71", "73"],
               missed_stops_text_only: nil,
               connection_points_text_only: nil
             } = hd(data)
    end

    test "parses detours from file w route segments" do
      data = GetDetours.get_detours(true, true)
      assert length(data) == 10

      assert %AlertsUI.Models.SkateDetour{
               route_segments: %{
                 after_detour: [
                   %{"lat" => 42.358975, "lon" => -71.093537},
                   %{"lat" => 42.358877, "lon" => -71.093476}
                 ],
                 before_detour: [
                   %{"lat" => 42.37304, "lon" => -71.117686},
                   %{"lat" => 42.373096, "lon" => -71.117908}
                 ],
                 bypassed_segment: [
                   %{"lat" => 42.365601, "lon" => -71.104053},
                   %{"lat" => 42.365547, "lon" => -71.103954}
                 ],
                 detour_segment: [
                   %{"lat" => 42.365733, "lon" => -71.104244},
                   %{"lat" => 42.365588, "lon" => -71.104}
                 ]
               }
             } = hd(data)
    end
  end
end
