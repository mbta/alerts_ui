defmodule AlertsUIWeb.CreateAlertLive.Helpers.DuplicateCheckerTest do
  @moduledoc false
  use AlertsUI.DataCase, async: false
  import AlertsUI.Support.Factory
  alias AlertsUIWeb.CreateAlertLive.Helpers.DuplicateChecker

  describe "check_duplicates/1" do
    test "finds duplicate facility alerts" do
      _alert_to_check =
        insert(:alert, %{
          alert_id: "123",
          primary_service_type: "access",
          original_facility_selections: ["elev_12|12", "elev_13|13"],
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-31 00:00:00Z]
        })

      _closed_alert =
        insert(:alert, %{
          alert_id: "111",
          closed_timestamp: ~U[2026-12-15 00:00:00Z],
          primary_service_type: "access",
          original_facility_selections: ["elev_12|12", "elev_13|13"],
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-15 00:00:00Z]
        })

      _not_alike_alert =
        insert(:alert, %{
          alert_id: "222",
          primary_service_type: "access",
          original_facility_selections: ["elev_0|0", "elev_13|13"],
          active_period_start: ~U[2026-12-05 00:00:00Z],
          active_period_end: ~U[2026-12-15 00:00:00Z]
        })

      matching_alert =
        insert(:alert, %{
          alert_id: "333",
          primary_service_type: "access",
          original_facility_selections: ["elev_12|12", "elev_13|13"],
          active_period_start: ~U[2026-12-05 00:00:00Z],
          active_period_end: ~U[2026-12-15 00:00:00Z]
        })

      result = DuplicateChecker.check_duplicates("123")
      assert result == [matching_alert.alert_id]
    end

    test "finds duplicate bus delay alerts" do
      alert_to_check =
        insert(:alert, %{
          alert_id: "123",
          primary_service_type: "3",
          original_route_selections: ["10|10", "11|11"],
          effect_detail: "DELAY",
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-31 00:00:00Z]
        })

      _not_alike_alert =
        insert(:alert, %{
          alert_id: "111",
          primary_service_type: "3",
          effect_detail: "DELAY",
          original_route_selections: ["77|77", "99|99"],
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-15 00:00:00Z]
        })

      _times_no_overlap_alert =
        insert(:alert, %{
          alert_id: "222",
          primary_service_type: "3",
          original_route_selections: ["10|10", "11|11"],
          effect_detail: "DELAY",
          active_period_start: ~U[2027-01-01 00:00:00Z],
          active_period_end: ~U[2027-01-15 00:00:00Z]
        })

      matching_alert =
        insert(:alert, %{
          alert_id: "333",
          primary_service_type: "3",
          original_route_selections: ["10|10", "99|00"],
          effect_detail: "DELAY",
          active_period_start: ~U[2026-11-20 00:00:00Z],
          active_period_end: ~U[2026-12-15 00:00:00Z]
        })

      result = DuplicateChecker.check_duplicates(alert_to_check)
      assert result == [matching_alert.alert_id]
    end

    test "finds duplicate bus detour alert" do
      alert_to_check =
        insert(:alert, %{
          alert_id: "123",
          primary_service_type: "3",
          effect_detail: "DETOUR",
          original_route_selections: ["10|10"],
          original_direction_selections: ["Inbound|1"],
          original_stop_selections: ["43 W Dedham St|1382", "Dartmouth St|11384"],
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-31 00:00:00Z]
        })

      _routes_not_alike_alert =
        insert(:alert, %{
          alert_id: "111",
          primary_service_type: "3",
          effect_detail: "DETOUR",
          original_route_selections: ["9|9"],
          original_direction_selections: ["Inbound|1"],
          original_stop_selections: ["43 W Dedham St|1382", "Dartmouth St|11384"],
          active_period_start: ~U[2026-11-15 00:00:00Z],
          active_period_end: ~U[2027-01-15 00:00:00Z]
        })

      _directions_not_alike_alert =
        insert(:alert, %{
          alert_id: "222",
          primary_service_type: "3",
          effect_detail: "DETOUR",
          original_route_selections: ["10|10"],
          original_direction_selections: ["Outbound|0"],
          original_stop_selections: ["43 W Dedham St|1382", "Dartmouth St|11384"],
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-31 00:00:00Z]
        })

      _stops_not_alike_alert =
        insert(:alert, %{
          alert_id: "333",
          primary_service_type: "3",
          effect_detail: "DETOUR",
          original_route_selections: ["10|10"],
          original_direction_selections: ["Inbound|1"],
          original_stop_selections: ["E Broadway@I St|43", "E Broadway@H St|44"],
          active_period_start: ~U[2026-12-01 00:00:00Z],
          active_period_end: ~U[2026-12-31 00:00:00Z]
        })

      _times_no_overlap_alert =
        insert(:alert, %{
          alert_id: "444",
          primary_service_type: "3",
          effect_detail: "DETOUR",
          original_route_selections: ["10|10"],
          original_direction_selections: ["Inbound|1"],
          original_stop_selections: ["43 W Dedham St|1382", "Dartmouth St|11384"],
          active_period_start: ~U[2026-11-20 00:00:00Z],
          active_period_end: ~U[2026-11-25 00:00:00Z]
        })

      matching_alert =
        insert(:alert, %{
          alert_id: "555",
          primary_service_type: "3",
          effect_detail: "DETOUR",
          original_route_selections: ["10|10"],
          original_direction_selections: ["Both|default"],
          original_stop_selections: ["Dartmouth St|11384", "Boylston St|143"],
          active_period_start: ~U[2026-11-20 00:00:00Z],
          active_period_end: ~U[2026-12-15 00:00:00Z]
        })

      result = DuplicateChecker.check_duplicates(alert_to_check)
      assert result == [matching_alert.alert_id]
    end
  end
end
