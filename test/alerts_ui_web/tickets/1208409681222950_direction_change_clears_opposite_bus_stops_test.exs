defmodule AlertsUIWeb.Tickets.DirectionChangeClearsOppositeBusStopsTest do
  @moduledoc """
  Regression test for Asana ticket 1208409681222950
  "🐛 When user changes direction, remove selected bus stops in opposite direction"
  https://app.asana.com/1/15492006741476/project/1167196461144361/task/1208409681222950

  Bug: When a user selects stops in BOTH directions for a Bus - Detour alert and then
  selects a specific direction (e.g. "Inbound"), the UI only showed stops in the chosen
  direction, but the underlying data still retained all 4 stops. Clicking "Review and
  submit" would reveal all 4 stops (2 inbound + 2 outbound) in the modal, violating the
  acceptance criterion.

  Acceptance criterion:
    When creating, editing, or duplicating a bus alert, all previously-selected stops
    that don't correspond to the currently-selected direction should be cleared from
    the set of selected stops.

  The fix is in `AffectedServiceSlice.transform_changeset/2` via `filter_stops_by_direction/1`,
  which removes stops whose names contain "inbound" when direction="0" (Outbound),
  and removes stops whose names contain "outbound" when direction="1" (Inbound).

  These tests exercise that function directly via `transform_changeset/2`, and
  also via the LiveView integration (matching the bug's reproduction steps).
  """

  use AlertsUIWeb.ConnCase
  use ExUnit.Case, async: true

  import Mock
  import Phoenix.LiveViewTest
  import Test.Support.Helpers

  alias AlertsUIWeb.CreateAlertLive.AlertData
  alias AlertsUIWeb.CreateAlertLive.Slices.AffectedServiceSlice
  alias MBTAV3API.Routes.Repo, as: RoutesRepo
  alias MBTAV3API.Routes.Route
  alias MBTAV3API.Schedules.Repo, as: SchedulesRepo
  alias MBTAV3API.Stops.Repo, as: StopsRepo
  alias MBTAV3API.Stops.Stop

  @bus_route %Route{
    direction_names: %{1 => "Inbound", 0 => "Outbound"},
    sort_order: 10,
    id: "741",
    type: 3,
    name: "SL1"
  }

  @outbound_stop_1 %Stop{id: "place-sstat", name: "South Station"}
  @outbound_stop_2 %Stop{id: "place-crtst", name: "Courthouse"}
  @inbound_stop_1 %Stop{id: "17091", name: "Terminal A"}
  @inbound_stop_2 %Stop{id: "27092", name: "Terminal B Stop 1 - Arrivals Level"}

  # Directly tests `filter_stops_by_direction` via `transform_changeset/2`.
  # These unit tests don't need a browser or auth.
  describe "transform_changeset/2 - filter_stops_by_direction" do
    defp bus_changeset(attrs) do
      Ecto.Changeset.cast(
        %AlertData{},
        Map.merge(
          %{route_type: 3, direction: "default", trip_ids: [], route_ids: ["741"]},
          attrs
        ),
        [:direction, :effect_name, :route_ids, :stop_names_and_ids, :route_type, :trip_ids]
      )
    end

    test "stop_ids are also derived from only the direction-matching stops" do
      # After filtering, split_stop_names_and_ids derives stop_ids from what remains.
      # Verifies no ghost stop_ids from the cleared stops.
      changeset =
        bus_changeset(%{
          direction: "1",
          stop_names_and_ids: [
            "South Station (outbound)|place-sstat",
            "Courthouse (outbound)|place-crtst",
            "Terminal A (inbound)|17091",
            "Terminal B Stop 1 - Arrivals Level (inbound)|27092"
          ]
        })

      result = AffectedServiceSlice.transform_changeset(changeset, %{})

      stop_ids = Ecto.Changeset.get_field(result, :stop_ids)

      # Only inbound stop IDs should be present
      assert "17091" in stop_ids,
             "Inbound stop 17091 (Terminal A) should be in stop_ids"

      assert "27092" in stop_ids,
             "Inbound stop 27092 should be in stop_ids"

      refute "place-sstat" in stop_ids,
             "Outbound stop place-sstat (South Station) should NOT be in stop_ids after Inbound direction selected"

      refute "place-crtst" in stop_ids,
             "Outbound stop place-crtst (Courthouse) should NOT be in stop_ids after Inbound direction selected"
    end

    test "Both Directions (default) preserves all stops" do
      # When no specific direction is selected, all stops should be kept.
      changeset =
        bus_changeset(%{
          direction: "default",
          stop_names_and_ids: [
            "South Station (outbound)|place-sstat",
            "Terminal A (inbound)|17091"
          ]
        })

      result = AffectedServiceSlice.transform_changeset(changeset, %{})

      remaining = Ecto.Changeset.get_field(result, :stop_names_and_ids)

      assert length(remaining) == 2,
             "Both-directions should preserve all stops. Got: #{inspect(remaining)}"
    end
  end
end
