defmodule AlertsUI.Trapeze.ImporterTest do
  @moduledoc false
  alias AlertsUI.Trapeze.Models.TrapezeMonitor
  use AlertsUI.DataCase, async: false

  alias AlertsUI.Models.Alert
  alias AlertsUI.Trapeze.Importer
  alias AlertsUI.Trapeze.Monitor
  alias AlertsUI.Trapeze.SFTP
  alias MBTAV3API.Facilities.Facility
  alias MBTAV3API.Facilities.Repo, as: FacilitiesRepo
  alias MBTAV3API.Routes.Repo, as: RoutesRepo
  alias MBTAV3API.Routes.Route
  alias MBTAV3API.Stops.Repo, as: StopsRepo
  alias MBTAV3API.Stops.Stop

  import AlertsUI.Support.Factory
  import ExUnit.CaptureLog
  import Test.Support.Helpers

  import Mock

  @route %Route{
    id: "Red",
    type: 1
  }
  @stop %Stop{
    id: "place-alfcl",
    name: "Aquarium",
    type: "stop",
    child_ids: ["place"]
  }

  def facility_with_id(id) do
    %Facility{
      id: id,
      type: "ESCALATOR",
      short_name: "Platform to Russell Field",
      long_name: "Alewife Escalator 349 (Platform to Russell Field)",
      stop: @stop,
      latitude: 42.395428,
      longitude: -71.142483,
      properties: [
        %{name: "direction", value: "up"},
        %{name: "excludes-stop", value: 141},
        %{name: "excludes-stop", value: 9_070_061},
        %{name: "excludes-stop", value: "door-alfcl-alewife"},
        %{name: "excludes-stop", value: "door-alfcl-busway"},
        %{name: "excludes-stop", value: "door-alfcl-cambridgepark"},
        %{name: "excludes-stop", value: "door-alfcl-pathbusway"},
        %{name: "excludes-stop", value: "door-alfcl-steel"}
      ]
    }
  end

  def get(work_order_id),
    do:
      Repo.one(
        from a in Alert,
          where: a.work_order_id == ^work_order_id,
          preload: [:informed_entity, :active_period]
      )

  def latest_monitor,
    do: Repo.one(from t in TrapezeMonitor, order_by: [desc: t.created_at], limit: 1)

  describe "perform" do
    test "with incomplete configuration stops early" do
      with_mocks([
        {FacilitiesRepo, [], [get: fn _ -> nil end]}
      ]) do
        reassign_env(:alerts_ui, :trapeze_sftp_host, "")
        reassign_env(:alerts_ui, :trapeze_sftp_port, "")
        reassign_env(:alerts_ui, :trapeze_sftp_user, "")
        reassign_env(:alerts_ui, :trapeze_sftp_password, "")
        reassign_env(:alerts_ui, :trapeze_sftp_filename, "")

        {result, log} = with_log(fn -> Importer.perform([], %{}) end)

        assert log =~ ~r/warning.*AlertsUI.Trapeze.Monitor: Missing Configuration/
        assert result == {:ok, "Missing Configuration"}
      end
    end

    test "completes" do
      with_mocks([
        {FacilitiesRepo, [], [get: fn _ -> nil end]},
        {SFTP, [],
         [
           source_description: fn ->
             %{host: "host", port: 22, user: "user", filename: "filename", password: "password"}
           end,
           fetch: fn _ -> {:ok, {[], nil}} end
         ]}
      ]) do
        before_monitor = latest_monitor()

        with_log(fn -> Importer.perform([], %{}) end)

        after_monitor = latest_monitor()
        assert before_monitor == nil
        assert after_monitor != nil
      end
    end

    test "can be disabled with config env" do
      with_mocks([
        {FacilitiesRepo, [], [get: fn _ -> nil end]},
        {SFTP, [],
         [
           source_description: fn ->
             %{host: "host", port: 22, user: "user", filename: "filename", password: "password"}
           end,
           fetch: fn _ -> {:ok, {[], nil}} end
         ]}
      ]) do
        reassign_env(:alerts_ui, :trapeze_import?, false)
        {result, log} = with_log(fn -> Importer.perform([], %{}) end)

        assert log =~
                 ~r/Environment Flag Disabled/

        assert result == {:ok, "\"trapeze_import?\" Environment Flag Disabled"}
      end
    end
  end

  describe "process_feed" do
    test "turns Trapeze lines into Alerts" do
      facility_891 = facility_with_id("891")
      facility_502 = facility_with_id("502")
      facility_444 = facility_with_id("444")
      facility_800 = facility_with_id("800")

      with_mocks([
        {FacilitiesRepo, [],
         [
           get: fn _ -> facility_891 end,
           get_by_type: fn _, _opts ->
             [facility_891, facility_502, facility_444, facility_800]
           end
         ]},
        {StopsRepo, [],
         [get: fn _ -> @stop end, get!: fn _ -> @stop end, all: fn _, _ -> [@stop] end]},
        {RoutesRepo, [], [by_stop: fn _ -> [@route] end]}
      ]) do
        input = [
          "2026-02-17T12:52:38-05:00|FP-DWNXST-ELEV-891|ELEV-891|ELEVATOR, DOWNTOWN CROSSING EL-891, OL NB-FRANKLIN ST|ORANGE LINE,RED LINE - MAIN|310-2026-184|2026-01-12T15:50:03+00:00|2026-01-12T15:52:14+00:00|2026-01-12T15:50:03+00:00||OPEN",
          "2026-02-17T12:52:38-05:00|FP-STATST-ESCL-502|ESCL-502|ESCALATOR, STATE ESC-502, BLUE LINE NB--LOBBY|BLUE LINE,ORANGE LINE|310-2026-180|2026-01-12T11:29:05+00:00|2026-01-12T11:31:37+00:00|2026-01-12T11:29:05+00:00|2026-01-12T13:29:05+00:00|CLOSED",
          "2026-02-17T12:52:38-05:00|FP-GOVCST-ESCL-444|ESCL-444|ESCALATOR, GOVERNMENT CENTER ESC-444, ST -LVL - GL|BLUE LINE|310-2026-163|2026-01-11T05:23:58+00:00|2026-01-11T05:25:38+00:00|2026-01-11T05:23:58+00:00||OPEN",
          "2026-02-17T12:52:38-05:00|FS-GOVCST-ESCL-800|ESCL-800|special secret escalator|BLUE LINE|310-2026-222|2026-01-11T05:23:58+00:00|2026-01-11T05:25:38+00:00|2026-01-11T05:23:58+00:00||OPEN"
        ]

        with_log(fn ->
          Monitor.start()
          Importer.process_feed(input)
          Monitor.stop()
        end)

        alert_1 = get("310-2026-184")
        alert_2 = get("310-2026-180")
        alert_3 = get("310-2026-163")
        alert_4 = get("310-2026-222")

        assert alert_1
        assert alert_1.closed_timestamp == nil
        assert alert_2 == nil
        assert alert_3
        assert alert_3.closed_timestamp == nil
        assert alert_4 == nil
      end
    end

    test "continues processing if an error happens" do
      facility_891 = facility_with_id("891")
      facility_502 = facility_with_id("502")
      facility_444 = facility_with_id("444")

      with_mocks([
        {FacilitiesRepo, [],
         [
           get_by_type: fn _, _opts ->
             [facility_891, facility_502, facility_444]
           end,
           get: fn
             "502" -> raise "This is an error."
             _ -> facility_891
           end
         ]},
        {StopsRepo, [],
         [get: fn _ -> @stop end, get!: fn _ -> @stop end, all: fn _, _ -> [@stop] end]},
        {RoutesRepo, [], [by_stop: fn _ -> [@route] end]}
      ]) do
        input = [
          "2026-02-17T12:52:38-05:00|FP-DWNXST-ELEV-891|ELEV-891|ELEVATOR, DOWNTOWN CROSSING EL-891, OL NB-FRANKLIN ST|ORANGE LINE,RED LINE - MAIN|310-2026-184|2026-01-12T15:50:03+00:00|2026-01-12T15:52:14+00:00|2026-01-12T15:50:03+00:00||OPEN",
          "2026-02-17T12:52:38-05:00|FP-STATST-ESCL-502|ESCL-502|ESCALATOR, STATE ESC-502, BLUE LINE NB--LOBBY|BLUE LINE,ORANGE LINE|310-2026-180|2026-01-12T11:29:05+00:00|2026-01-12T11:31:37+00:00|2026-01-12T11:29:05+00:00||OPEN",
          "2026-02-17T12:52:38-05:00|FP-GOVCST-ESCL-444|ESCL-444|ESCALATOR, GOVERNMENT CENTER ESC-444, ST -LVL - GL|BLUE LINE|310-2026-163|2026-01-11T05:23:58+00:00|2026-01-11T05:25:38+00:00|2026-01-11T05:23:58+00:00||OPEN"
        ]

        with_log(fn ->
          Monitor.start()
          Importer.process_feed(input)
          Monitor.stop()
        end)

        alert_1 = get("310-2026-184")
        alert_2 = get("310-2026-180")
        alert_3 = get("310-2026-163")

        assert alert_1
        assert alert_2 == nil
        assert alert_3
      end
    end

    test "does not make a new alert if a manual one for this facility exists" do
      facility_891 = facility_with_id("891")

      with_mocks([
        {FacilitiesRepo, [],
         [
           get: fn _ -> facility_891 end,
           get_by_type: fn _, _opts ->
             [facility_891]
           end
         ]},
        {StopsRepo, [], [get: fn _ -> @stop end, get!: fn _ -> @stop end]},
        {RoutesRepo, [], [by_stop: fn _ -> [@route] end]}
      ]) do
        input = [
          "2026-02-17T12:52:38-05:00|FP-DWNXST-ELEV-891|ELEV-891|ELEVATOR, DOWNTOWN CROSSING EL-891, OL NB-FRANKLIN ST|ORANGE LINE,RED LINE - MAIN|310-2026-184|2026-01-12T15:50:03+00:00|2026-01-12T15:52:14+00:00|2026-01-12T15:50:03+00:00||OPEN"
        ]

        existing =
          insert(:alert, %{
            work_order_id: nil,
            effect_name: "Elevator Closure",
            primary_service_type: "access",
            original_facility_selections: ["this is a label|891"]
          })

        with_log(fn ->
          Monitor.start()
          Importer.process_feed(input)
          Monitor.stop()
        end)

        alert_1 = get("310-2026-184")

        assert existing
        refute alert_1
      end
    end

    test "handles multiple work orders for the same elevator" do
      facility_891 = facility_with_id("891")

      with_mocks([
        {FacilitiesRepo, [],
         [
           get: fn _ -> facility_891 end,
           get_by_type: fn _, _opts ->
             [facility_891]
           end
         ]},
        {StopsRepo, [],
         [get: fn _ -> @stop end, get!: fn _ -> @stop end, all: fn _, _ -> [@stop] end]},
        {RoutesRepo, [], [by_stop: fn _ -> [@route] end]}
      ]) do
        input = [
          "2026-02-17T12:52:38-05:00|FP-DWNXST-ELEV-891|ELEV-891|ELEVATOR, DOWNTOWN CROSSING EL-891, OL NB-FRANKLIN ST|ORANGE LINE,RED LINE - MAIN|310-2026-184|2026-01-12T15:50:03+00:00|2026-01-12T15:52:14+00:00|2026-01-12T15:50:03+00:00||OPEN",
          "2026-02-17T12:52:38-05:00|FP-DWNXST-ELEV-891|ELEV-891|ELEVATOR, DOWNTOWN CROSSING EL-891, OL NB-FRANKLIN ST|ORANGE LINE,RED LINE - MAIN|310-2026-999|2026-01-12T15:50:03+00:00|2026-01-12T15:52:14+00:00|2026-01-12T15:50:03+00:00||OPEN"
        ]

        with_log(fn ->
          Monitor.start()
          Importer.process_feed(input)
          Monitor.stop()
        end)

        alert_1 = get("310-2026-184")
        alert_2 = get("310-2026-999")

        assert alert_1
        assert alert_2
      end
    end
  end

  describe "persist" do
    test "alert does exist, and closed_timestamp is nil, save it" do
      existing_alert =
        insert(:alert, %{
          work_order_id: "TESTORDER1",
          closed_timestamp: nil
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          original_facility_selections: ["stop|123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: nil,
          status: :open
        })

      alert = Repo.reload!(existing_alert)
      assert alert.closed_timestamp == nil
      assert result == {:ok, "Alert 123: open -> open: IGNORE open, no change"}
    end

    test "alert for this facility exists and can close automatically, close it" do
      existing_alert =
        insert(:alert, %{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          closed_timestamp: nil,
          original_facility_selections: ["stop|123"],
          work_order_id: nil,
          trapeze_autoclosable: true,
          created_at: ~U[2026-02-18 08:01:00Z]
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      alert = Repo.reload!(existing_alert)
      assert alert.closed_timestamp == DateTime.now!("Etc/UTC") |> DateTime.truncate(:second)
      assert result == {:ok, "Alert 123: open -> closed: CLOSE"}
    end

    test "alert for this facility exists and can close automatically, but alert created manually after closed timestamp- don't close" do
      existing_alert =
        insert(:alert, %{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          closed_timestamp: nil,
          original_facility_selections: ["stop|123"],
          work_order_id: nil,
          trapeze_autoclosable: true,
          created_at: ~U[2026-02-20 08:01:00Z],
          source: :ALERTS_MANAGER
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      alert = Repo.reload!(existing_alert)
      assert is_nil(alert.closed_timestamp)

      assert result ==
               {:ok,
                "Alert 123: open -> open: IGNORE - manual creation time after closed timestamp - can't close automatically"}
    end

    test "alert for this facility exists and can close automatically, alert created automatically after closed timestamp- close" do
      existing_alert =
        insert(:alert, %{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          closed_timestamp: nil,
          original_facility_selections: ["stop|123"],
          work_order_id: nil,
          trapeze_autoclosable: true,
          created_at: ~U[2026-02-20 08:01:00Z],
          source: :TRAPEZE
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      alert = Repo.reload!(existing_alert)
      refute is_nil(alert.closed_timestamp)
      assert result == {:ok, "Alert 123: open -> closed: CLOSE"}
    end

    test "2 alerts for this facility exist and can close automatically, but one was created manually- close both" do
      alert_base = %{
        alert_id: "123",
        primary_service_type: "access",
        effect_name: "Elevator Closure",
        closed_timestamp: nil,
        original_facility_selections: ["stop|123"],
        work_order_id: nil,
        trapeze_autoclosable: true,
        created_at: ~U[2026-02-18 08:01:00Z],
        source: :ALERTS_MANAGER
      }

      manual_alert =
        insert(:alert, alert_base)

      trapeze_alert =
        insert(
          :alert,
          Map.merge(alert_base, %{
            alert_id: "234",
            source: :TRAPEZE
          })
        )

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      manual_alert_reloaded = Repo.reload!(manual_alert)
      refute is_nil(manual_alert_reloaded.closed_timestamp)

      trapeze_alert_reloaded = Repo.reload!(trapeze_alert)
      refute is_nil(trapeze_alert_reloaded.closed_timestamp)

      assert result == {:ok, "Alert 123: open -> closed: CLOSE, Alert 234: open -> closed: CLOSE"}
    end

    test "2 alerts for this facility exist and can close automatically, both created manually- close both" do
      alert = %{
        alert_id: "123",
        primary_service_type: "access",
        effect_name: "Elevator Closure",
        closed_timestamp: nil,
        original_facility_selections: ["stop|123"],
        work_order_id: nil,
        trapeze_autoclosable: true,
        created_at: ~U[2026-02-18 08:01:00Z],
        source: :ALERTS_MANAGER
      }

      manual_alert =
        insert(:alert, alert)

      manual_alert_2 =
        insert(:alert, Map.put(alert, :alert_id, "234"))

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      manual_alert_reloaded = Repo.reload!(manual_alert)
      refute is_nil(manual_alert_reloaded.closed_timestamp)

      manual_alert_2_reloaded = Repo.reload!(manual_alert_2)
      refute is_nil(manual_alert_2_reloaded.closed_timestamp)

      assert result == {:ok, "Alert 123: open -> closed: CLOSE, Alert 234: open -> closed: CLOSE"}
    end

    test "2 alerts for this facility exist and can close automatically, but one was created manually after the work order closed- close one" do
      alert_base = %{
        alert_id: "123",
        primary_service_type: "access",
        effect_name: "Elevator Closure",
        closed_timestamp: nil,
        original_facility_selections: ["stop|123"],
        work_order_id: nil,
        trapeze_autoclosable: true,
        created_at: ~U[2026-02-18 08:01:00Z],
        source: :ALERTS_MANAGER
      }

      manual_alert = insert(:alert, alert_base)

      manual_alert_2 =
        insert(
          :alert,
          Map.merge(alert_base, %{
            alert_id: "234",
            created_at: ~U[2026-02-20 08:01:00Z]
          })
        )

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      manual_alert_reloaded = Repo.reload!(manual_alert)
      refute is_nil(manual_alert_reloaded.closed_timestamp)

      manual_alert_2_reloaded = Repo.reload!(manual_alert_2)
      assert is_nil(manual_alert_2_reloaded.closed_timestamp)

      assert result ==
               {:ok,
                "Alert 123: open -> closed: CLOSE, Alert 234: open -> open: IGNORE - manual creation time after closed timestamp - can't close automatically"}
    end

    test "alert for this facility exists but can't close automatically, ignore it" do
      existing_alert =
        insert(:alert, %{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          closed_timestamp: nil,
          original_facility_selections: ["stop|123"],
          work_order_id: nil,
          trapeze_autoclosable: false
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          facility_ids: ["123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      alert = Repo.reload!(existing_alert)
      assert alert.closed_timestamp == nil

      assert result ==
               {:ok,
                "Alert 123: open -> open: IGNORE - fallback case - can't close automatically"}
    end

    test "alert does exist, and closed_timestamp exists, close it" do
      existing_alert =
        insert(:alert, %{
          work_order_id: "TESTORDER1",
          closed_timestamp: nil,
          trapeze_autoclosable: true,
          created_at: ~U[2026-02-18 08:01:00Z]
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          original_facility_selections: ["stop|123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      alert = Repo.reload!(existing_alert)
      refute is_nil(alert.closed_timestamp)
      assert result == {:ok, "Alert 123: open -> closed: CLOSE"}
    end

    test "alert does not exist, but closed_timestamp is nil, save it" do
      facility_123 = facility_with_id("123")

      with_mocks([
        {FacilitiesRepo, [],
         [
           get: fn _ -> facility_123 end,
           get_by_type: fn _, _opts ->
             [facility_123]
           end
         ]},
        {StopsRepo, [],
         [get: fn _ -> @stop end, get!: fn _ -> @stop end, all: fn _, _ -> [@stop] end]},
        {RoutesRepo, [], [by_stop: fn _ -> [@route] end]}
      ]) do
        result =
          Importer.persist(%{
            work_order_id: "TESTORDER1",
            primary_service_type: "access",
            facility_ids: ["123"],
            description_text: "ok",
            header_text: "hello",
            effect_name: "Escalator Closure",
            active_period_start: ~U[2024-04-30 16:54:00Z],
            notification_period_start: ~U[2024-04-30 16:54:00Z],
            active_period_end_specifier: :until_further_notice,
            active_period_start_specifier: :custom,
            cause_detail: "ESCALATOR_CLOSURE",
            closed_timestamp: nil,
            status: :open
          })

        maybe_alert = get("TESTORDER1")
        assert maybe_alert != nil
        assert result == {:ok, "none -> open: CREATE"}
      end
    end

    test "alert does not exist, but closed_timestamp exists, ignore it" do
      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          original_facility_selections: ["stop|123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-19 08:01:00Z],
          status: :closed
        })

      maybe_alert = get("TESTORDER1")
      assert maybe_alert == nil
      assert result == {:ok, "none -> closed: IGNORE already closed"}
    end

    test "alert is closed, but open in import, ignore it" do
      existing_alert =
        insert(:alert, %{
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-14T12:00:00Z]
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          original_facility_selections: ["stop|123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: nil,
          status: :open
        })

      alert = Repo.reload!(existing_alert)
      assert alert.closed_timestamp == ~U[2026-02-14T12:00:00Z]
      assert result == {:ok, "Alert 123: closed -> open: IGNORE closed manually"}
    end

    test "alert is closed, but closed in import, ignore it" do
      existing_alert =
        insert(:alert, %{
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-14T12:00:00Z]
        })

      result =
        Importer.persist(%{
          primary_service_type: "access",
          effect_name: "Elevator Closure",
          original_facility_selections: ["stop|123"],
          work_order_id: "TESTORDER1",
          closed_timestamp: ~U[2026-02-14T12:00:00Z],
          status: :closed
        })

      alert = Repo.reload!(existing_alert)
      assert alert.closed_timestamp == ~U[2026-02-14T12:00:00Z]
      assert result == {:ok, "Alert 123: closed -> closed: IGNORE closed, no change"}
    end

    test "properly creates an informed entity and active period" do
      facility_123 = facility_with_id("123")

      with_mocks([
        {FacilitiesRepo, [],
         [
           get: fn _ -> facility_123 end,
           get_by_type: fn _, _opts ->
             [facility_123]
           end
         ]},
        {StopsRepo, [],
         [get: fn _ -> @stop end, get!: fn _ -> @stop end, all: fn _, _ -> [@stop] end]},
        {RoutesRepo, [], [by_stop: fn _ -> [@route] end]}
      ]) do
        start_datetime = ~U[2024-04-30 16:54:00Z]

        Importer.persist(%{
          work_order_id: "TESTORDER1",
          primary_service_type: "access",
          facility_ids: ["123"],
          description_text: "ok",
          header_text: "hello",
          effect_name: "Escalator Closure",
          active_period_start: start_datetime,
          notification_period_start: ~U[2024-04-30 16:54:00Z],
          active_period_end_specifier: :until_further_notice,
          active_period_start_specifier: :custom,
          cause_detail: "ESCALATOR_CLOSURE",
          closed_timestamp: nil,
          status: :open
        })

        alert = get("TESTORDER1")
        assert alert.informed_entity != [%{facility_id: "891"}]

        assert alert.active_period != [
                 %{
                   start:
                     start_datetime
                     |> DateTime.from_naive!("America/New_York")
                     |> DateTime.shift_zone!("Etc/UTC"),
                   end: nil
                 }
               ]
      end
    end
  end
end
