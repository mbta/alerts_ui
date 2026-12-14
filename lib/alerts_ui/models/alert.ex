defmodule AlertsUI.Models.Alert do
  @moduledoc """
    Models an alert

    Notes on some fields:
    several fields are meant to store information about the things that were originally selected on the form, for
    use when editing/duplicating alerts, building alert history, and anywhere else convenient. The fields named
    original_<something>_selection are used for this purpose. They consist of an array of strings, which are pipe-
    delineated- "name|id". This module contains funcions for splitting those apart and returning just the names or ids.
    Primary service type is the selected route type from the form and can be string of a number 0-4, "access", or "systemwide"

    plaintext_reminder_selections is just a string of datetimes in EST. It's meant to be used for version history purposes and nothing else.
    It is not used for the form.

    Recurrence times are stored in their original EST form. They are meant for front-end use only.
  """
  use AlertsUI.Schema
  use Flop.Schema
  import Ecto.Changeset
  alias AlertsUI.Alerts
  alias AlertsUI.Helpers.DateTime, as: DTHelpers

  alias AlertsUI.Models.{
    ActivePeriod,
    AlertLifecycle,
    Cause,
    CustomFilters,
    DurationCertainty,
    Effect,
    InformedEntity,
    ReminderTime,
    SeverityLevel,
    Source
  }

  alias AlertsUI.Models.User

  alias MBTAV3API.Routes.Route
  alias MBTAV3API.Stops.Repo, as: StopsRepo

  @permitted_fields ~w(
  id
  created_at
  updated_at
  alert_id
  draft
  banner_text
  effect
  effect_detail
  effect_name
  cause
  cause_detail
  header_text
  description_text
  severity_level
  url
  service_effect_text
  short_header_text
  severity
  created_timestamp
  last_modified_timestamp
  last_push_notification_timestamp
  closed_timestamp
  recurrence_text
  alert_lifecycle
  duration_certainty
  notification_duration_certainty
  tts_header_text
  tts_description_text
  image_url
  image_alternative_text
  active_period_start
  active_period_end
  notification_period_start
  notification_period_end
  recurrence_days
  recurrence_start_time
  recurrence_end_time
  original_route_selections
  original_stop_selections
  original_trip_selections
  original_direction_selections
  original_facility_selections
  original_mode_selections
  plaintext_reminder_selections
  primary_service_type
  work_order_id
  skate_detour_id
  source
  recurring
  trapeze_autoclosable
  skate_autoclosable)a

  @cause Cause.causes()
  @effect Effect.effects()
  @severity_level SeverityLevel.severity_levels()
  @alert_lifecycle AlertLifecycle.alert_lifecycles()
  @duration_certainty DurationCertainty.duration_certainties()
  @sources Source.sources()

  @type t :: %__MODULE__{
          active_period: [ActivePeriod.t()] | nil,
          active_period_start: DateTime.t() | nil,
          active_period_end: DateTime.t() | nil,
          alert_id: String.t(),
          alert_lifecycle: atom() | nil,
          banner_text: String.t() | nil,
          trapeze_autoclosable: boolean(),
          skate_autoclosable: boolean(),
          cause: atom() | nil,
          cause_detail: String.t() | nil,
          closed_timestamp: DateTime.t() | nil,
          created_at: DateTime.t(),
          created_timestamp: DateTime.t(),
          description_text: String.t(),
          draft: boolean(),
          duration_certainty: atom() | nil,
          notification_duration_certainty: atom() | nil,
          effect: atom() | nil,
          effect_detail: String.t() | nil,
          effect_name: String.t() | nil,
          header_text: String.t(),
          id: Ecto.UUID,
          informed_entity: [InformedEntity.t()] | nil,
          image_url: String.t() | nil,
          image_alternative_text: String.t() | nil,
          last_modified_timestamp: DateTime.t() | nil,
          last_push_notification_timestamp: DateTime.t() | nil,
          notification_period_start: DateTime.t() | nil,
          notification_period_end: DateTime.t() | nil,
          original_route_selections: [String.t()] | nil,
          original_stop_selections: [String.t()] | nil,
          original_trip_selections: [String.t()] | nil,
          original_direction_selections: [String.t()] | nil,
          original_facility_selections: [String.t()] | nil,
          original_mode_selections: [integer()] | nil,
          plaintext_reminder_selections: String.t() | nil,
          primary_service_type: String.t(),
          recurrence_text: String.t() | nil,
          recurrence_days: [String.t()],
          recurrence_start_time: Time.t(),
          recurrence_end_time: Time.t(),
          reminder_times: [ReminderTime.t()] | nil,
          service_effect_text: String.t() | nil,
          severity: integer() | nil,
          severity_level: atom() | nil,
          short_header_text: String.t() | nil,
          source: atom() | nil,
          tts_header_text: String.t() | nil,
          tts_description_text: String.t() | nil,
          updated_at: DateTime.t(),
          url: String.t() | nil,
          user_id: User.id(),
          work_order_id: String.t() | nil,
          skate_detour_id: integer() | nil,
          recurring: boolean()
        }

  @flop_options [
    filterable: [
      :alert_id,
      :causes,
      :effect_detail,
      :text_content,
      :effects,
      :routes,
      :service_type,
      :timeline,
      :multi_column_search
    ],
    sortable: [
      :service_pill_sort_key,
      :effect_name,
      :integer_alert_id,
      :active_period_start,
      :active_period_end,
      :duration_certainty,
      :notification_period_end,
      :notification_period_start
    ],
    adapter_opts: [
      alias_fields: [:integer_alert_id, :service_pill_sort_key],
      compound_fields: [text_content: [:header_text, :description_text]],
      custom_fields: [
        causes: [
          filter: {CustomFilters, :causes_filter, []},
          ecto_type: {:array, :string},
          operators: [:==]
        ],
        effects: [
          filter: {CustomFilters, :effects_filter, []},
          ecto_type: {:array, :string},
          operators: [:==]
        ],
        routes: [
          filter: {CustomFilters, :routes_filter, []},
          bindings: [:informed_entity],
          ecto_type: {:array, :string},
          operators: [:==]
        ],
        service_type: [
          filter: {CustomFilters, :service_type_filter, []},
          ecto_type: {:array, :string},
          operators: [:==]
        ],
        timeline: [
          filter: {CustomFilters, :timeline_filter, []},
          ecto_type: :string,
          operators: [:==]
        ],
        multi_column_search: [
          filter: {CustomFilters, :multi_column_search_filter, []},
          ecto_type: :string,
          operators: [:==]
        ]
      ]
    ]
  ]

  schema "alerts" do
    belongs_to :user, User, on_replace: :nilify
    field :alert_id, :string
    field :effect, Ecto.Enum, values: @effect
    field :effect_detail, :string
    field :effect_name, :string
    field :banner_text, :string
    field :cause, Ecto.Enum, values: @cause
    field :cause_detail, :string
    field :header_text, :string
    field :description_text, :string, default: ""
    field :severity_level, Ecto.Enum, values: @severity_level
    field :url, :string
    field :service_effect_text, :string
    field :short_header_text, :string
    field :severity, :integer
    field :created_timestamp, :utc_datetime
    field :last_modified_timestamp, :utc_datetime
    field :last_push_notification_timestamp, :utc_datetime
    field :closed_timestamp, :utc_datetime
    field :recurrence_text, :string
    field :alert_lifecycle, Ecto.Enum, values: @alert_lifecycle
    field :duration_certainty, Ecto.Enum, values: @duration_certainty
    field :notification_duration_certainty, Ecto.Enum, values: @duration_certainty
    has_many :reminder_times, ReminderTime, on_replace: :delete_if_exists
    has_many :active_period, ActivePeriod, on_replace: :delete_if_exists
    field :active_period_start, :utc_datetime
    field :active_period_end, :utc_datetime
    field :trapeze_autoclosable, :boolean, default: false
    field :skate_autoclosable, :boolean, default: false
    field :image_url, :string
    field :image_alternative_text, :string
    field :tts_header_text, :string
    field :tts_description_text, :string
    has_many :informed_entity, InformedEntity, on_replace: :nilify
    field :draft, :boolean, default: false
    field :notification_period_start, :utc_datetime
    field :notification_period_end, :utc_datetime
    field :plaintext_reminder_selections, :string
    field :primary_service_type, :string
    field :source, Ecto.Enum, values: @sources, default: :ALERTS_MANAGER
    field :work_order_id, :string
    field :skate_detour_id, :integer
    field :recurring, :boolean

    field :recurrence_days, {:array, Ecto.Enum},
      values: ~w[sunday monday tuesday wednesday thursday friday saturday]a

    field :recurrence_start_time, :time
    field :recurrence_end_time, :time
    field :original_route_selections, {:array, :string}
    field :original_stop_selections, {:array, :string}
    field :original_trip_selections, {:array, :string}
    field :original_direction_selections, {:array, :string}
    field :original_facility_selections, {:array, :string}
    field :original_mode_selections, {:array, :integer}

    field :service_pill_sort_key, :string, virtual: true

    timestamps()
  end

  @spec changeset(any(), map(), keyword()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = alert, params, options \\ []) do
    alert
    |> cast(params, @permitted_fields)
    |> enforce_defaults(
      source: :ALERTS_MANAGER,
      trapeze_autoclosable: false,
      skate_autoclosable: false
    )
    |> cast_assoc(:reminder_times, required: false, with: &ReminderTime.changeset/2)
    |> remove_lingering_recurrence_values()
    |> validate_recurrence_days(options)
    |> validate_timestamps()
    |> validate_skate_detour()
    |> validate_inclusion(:effect, @effect)
    |> validate_inclusion(:cause, @cause)
    |> validate_inclusion(:severity_level, @severity_level)
    |> validate_inclusion(:alert_lifecycle, @alert_lifecycle)
    |> validate_inclusion(:duration_certainty, @duration_certainty)
    |> validate_required([:active_period_start, :header_text], message: "is required")
    |> cast_and_validate_active_periods(options)
    |> cast_and_validate_informed_entities(options)
    |> unique_constraint(:alert_id, name: :alerts_alert_id_index)
  end

  defp enforce_defaults(starting_changeset, fields_with_defaults) do
    fields_with_defaults
    |> Enum.reduce(starting_changeset, fn {key, default}, changeset ->
      # Use the effective field value (change > existing data > schema default), not
      # just the change. `get_change` is nil both when a field is unset AND when it's
      # set to its existing value, which would wrongly reset unchanged values to the
      # default on edit (e.g. flipping an auto-closable Trapeze alert back to false).
      case get_field(changeset, key) do
        "" -> put_change(changeset, key, default)
        nil -> put_change(changeset, key, default)
        _ -> changeset
      end
    end)
  end

  @spec draft_changeset(any(), map()) :: Ecto.Changeset.t()
  def draft_changeset(%__MODULE__{} = alert, params) do
    alert
    |> cast(params, @permitted_fields)
    |> cast_assoc(:active_period, required: false, with: &ActivePeriod.changeset/2)
    |> cast_assoc(:informed_entity, required: false, with: &InformedEntity.changeset/2)
    |> cast_assoc(:reminder_times, required: false, with: &ReminderTime.changeset/2)
    |> validate_acceptance(:draft, message: "draft status must be true")
    |> validate_inclusion(:effect, @effect)
    |> validate_inclusion(:cause, @cause)
    |> validate_inclusion(:severity_level, @severity_level)
    |> validate_inclusion(:alert_lifecycle, @alert_lifecycle)
    |> validate_inclusion(:duration_certainty, @duration_certainty)
    |> unique_constraint(:alert_id, name: :alerts_alert_id_index)
  end

  def get_direction(%__MODULE__{original_direction_selections: nil} = alert) do
    get_direction_from_informed_entities(alert.informed_entity)
  end

  def get_direction(%__MODULE__{} = alert) do
    get_direction_from_original_selections(alert)
  end

  defp get_direction_from_original_selections(alert) do
    case alert.original_direction_selections do
      [] -> nil
      [direction] -> get_route_id(direction)
      [direction | _] -> get_route_id(direction)
    end
  end

  defp get_direction_from_informed_entities([]), do: nil

  defp get_direction_from_informed_entities(informed_entities) do
    directions_list =
      informed_entities
      |> Enum.map(fn ie ->
        if is_nil(Map.get(ie, :direction_id)) do
          trip = Map.get(ie, :trip) || %{}
          Map.get(trip, :direction_id)
        else
          ie.direction_id
        end
      end)
      |> Enum.uniq()
      |> Enum.filter(&(!is_nil(&1)))

    if length(directions_list) == 1 do
      hd(directions_list) |> Integer.to_string()
    else
      nil
    end
  end

  @spec systemwide?(t()) :: boolean()
  def systemwide?(%__MODULE__{informed_entity: informed_entities}),
    do: Enum.any?(informed_entities, &(!InformedEntity.route_id?(&1)))

  @spec get_route_type(t()) :: Route.type_int() | nil
  def get_route_type(%__MODULE__{informed_entity: informed_entities} = alert) do
    if systemwide?(alert) do
      nil
    else
      do_get_route_type(informed_entities)
    end
  end

  def do_get_route_type([]), do: nil

  def do_get_route_type(informed_entities) do
    case Enum.any?(informed_entities, &(InformedEntity.route_type(&1) in [0, 1])) do
      true ->
        1

      false ->
        informed_entities
        |> hd()
        |> InformedEntity.route_type()
    end
  end

  @spec service_types(any()) :: [Route.type_int()]
  def service_types(%__MODULE__{informed_entity: nil}) do
    raise "this should never happen, does it?"
  end

  def service_types(%__MODULE__{informed_entity: []} = alert) do
    if alert.source == :IBI do
      alert.original_mode_selections
    else
      []
    end
  end

  def service_types(%__MODULE__{informed_entity: informed_entities} = alert) do
    if systemwide?(alert) do
      informed_entities
      |> Enum.map(&InformedEntity.route_type(&1))
      |> Enum.map(&simple_subway_type/1)
      |> Enum.uniq()
    else
      []
    end
  end

  # nearly all alerts should go through the "original selections" route
  # but as a fallback we can look at the informed entities instead.
  # facility alerts have route and stop ids in their informed entities
  # but we do not collect them

  def gather_route_ids(%__MODULE__{primary_service_type: "access"}), do: []

  def gather_route_ids(%__MODULE__{original_route_selections: nil} = alert) do
    gather_route_ids_from_informed_entities(alert.informed_entity)
  end

  def gather_route_ids(%__MODULE__{} = alert) do
    gather_route_ids_from_original_selections(alert)
  end

  def gather_facility_ids(%__MODULE__{original_facility_selections: nil} = alert) do
    gather_facility_ids_from_informed_entities(alert.informed_entity)
  end

  def gather_facility_ids(%__MODULE__{} = alert) do
    gather_facility_ids_from_original_selections(alert)
  end

  def gather_stop_ids(%__MODULE__{primary_service_type: "access"}), do: []

  def gather_stop_ids(%__MODULE__{original_stop_selections: nil} = alert) do
    gather_stop_ids_from_informed_entities(alert.informed_entity)
  end

  def gather_stop_ids(%__MODULE__{} = alert) do
    gather_stop_ids_from_original_selections(alert)
  end

  # in the case of a facility alert, there are stops in the informed entities but
  # we don't need to gather them for anything, so we skip it
  def gather_parent_stop_ids(%__MODULE__{primary_service_type: "access"}), do: []

  def gather_parent_stop_ids(%__MODULE__{original_stop_selections: nil} = alert) do
    gather_parent_stop_ids_from_informed_entities(alert.informed_entity)
  end

  def gather_parent_stop_ids(%__MODULE__{} = alert) do
    gather_parent_stop_ids_from_original_selections(alert)
  end

  def gather_trip_ids(%__MODULE__{original_trip_selections: nil} = alert) do
    gather_trip_ids_from_informed_entities(alert.informed_entity)
  end

  def gather_trip_ids(%__MODULE__{} = alert) do
    gather_trip_ids_from_original_selections(alert)
  end

  defp gather_route_ids_from_original_selections(alert) do
    alert.original_route_selections
    |> Enum.map(&get_route_id(&1))
    |> Enum.uniq()
  end

  defp gather_facility_ids_from_original_selections(alert) do
    alert.original_facility_selections
    |> Enum.map(&get_route_id(&1))
    |> Enum.uniq()
  end

  defp gather_stop_ids_from_original_selections(alert) do
    alert.original_stop_selections
    |> Enum.map(&get_route_id(&1))
    |> Enum.uniq()
  end

  defp gather_parent_stop_ids_from_original_selections(alert) do
    alert
    |> gather_stop_ids_from_original_selections()
    |> Enum.map(fn stop_id ->
      parent_stop = StopsRepo.get_parent(stop_id) || %{}
      Map.get(parent_stop, :id) || stop_id
    end)
    |> Enum.uniq()
  end

  defp gather_trip_ids_from_original_selections(alert) do
    alert.original_trip_selections
    |> Enum.map(&get_route_id(&1))
    |> Enum.uniq()
  end

  defp gather_route_ids_from_informed_entities(informed_entities) do
    informed_entities
    |> Enum.map(&Map.get(&1, :route_id))
    |> Enum.filter(&(!is_nil(&1)))
    |> Enum.uniq()
  end

  defp gather_facility_ids_from_informed_entities(informed_entities) do
    informed_entities
    |> Enum.map(&Map.get(&1, :facility_id))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp gather_stop_ids_from_informed_entities(informed_entities) do
    informed_entities
    |> Enum.map(&Map.get(&1, :stop_id))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp gather_parent_stop_ids_from_informed_entities(informed_entities) do
    informed_entities
    |> Enum.map(fn ie ->
      ie_stop_id = Map.get(ie, :stop_id)
      parent_stop = StopsRepo.get_parent(ie_stop_id) || %{}
      Map.get(parent_stop, :id) || ie_stop_id
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  def gather_trip_ids_from_informed_entities(informed_entities) do
    informed_entities
    |> Enum.map(fn ie ->
      case Map.get(ie, :trip) do
        nil -> nil
        trip -> Map.get(trip, :trip_id)
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  @spec get_original_names([String.t()] | nil) :: [String.t()]
  def get_original_names(nil), do: []

  def get_original_names(names_and_ids) do
    Enum.map(names_and_ids, &get_route_name/1)
  end

  @spec get_original_ids([String.t()] | nil) :: [String.t()]
  def get_original_ids(nil), do: []

  def get_original_ids(names_and_ids) do
    Enum.map(names_and_ids, &get_route_id/1)
  end

  @spec get_original_route_names_and_ids([String.t()] | nil) :: [{String.t(), String.t()}]

  def get_original_route_names_and_ids(nil), do: []

  def get_original_names_and_ids(names_and_ids) do
    Enum.map(names_and_ids || [], &get_route_name_and_id/1)
  end

  @spec get_route_name(String.t()) :: String.t()
  def get_route_name(name_and_id) do
    name_and_id |> String.split("|") |> name()
  end

  @spec get_route_id(String.t()) :: String.t()
  def get_route_id(name_and_id) do
    name_and_id |> String.split("|") |> id()
  end

  @spec get_route_name_and_id(String.t()) :: {String.t(), String.t()}
  def get_route_name_and_id(name_and_id) do
    pair = name_and_id |> String.split("|")
    {pair |> name(), pair |> id()}
  end

  defp name([name, _id]), do: name
  # backwards compatibility for older alerts
  defp name([name]), do: name
  defp name(_), do: nil

  defp id([id]), do: id
  defp id([_name, id]), do: id

  @spec simple_subway_type(Route.type_int()) :: Route.type_int()
  defp simple_subway_type(0), do: 1
  defp simple_subway_type(route_type), do: route_type

  @spec validate_skate_detour(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_skate_detour(changeset) do
    new_alert_detour_id = get_field(changeset, :skate_detour_id)
    current_alert_id = get_field(changeset, :alert_id)

    if is_nil(new_alert_detour_id) do
      changeset
    else
      existing_alerts = Alerts.get_matching_open_skate_alerts(new_alert_detour_id)

      # it's ok if there are no open alerts with this ID, OR the alert with the detour id is the one we're editing
      if Enum.empty?(existing_alerts) or
           current_alert_id in Enum.map(existing_alerts, & &1.alert_id) do
        changeset
      else
        add_error(
          changeset,
          :skate_detour_id,
          "Skate detour already in use by alert #{hd(existing_alerts).alert_id}"
        )
      end
    end
  end

  @spec validate_timestamps(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_timestamps(changeset) do
    active_period_end = get_field(changeset, :active_period_end)
    duration_certainty = get_field(changeset, :duration_certainty)

    if duration_certainty == :UNKNOWN && active_period_end do
      add_error(changeset, :active_period_end, "Alerts of unknown duration can't have end times")
    else
      changeset
    end
  end

  defp validate_recurrence_days(changeset, no_recurrence_days_validation: true), do: changeset

  defp validate_recurrence_days(changeset, options) do
    if Keyword.get(options, :no_recurrence_days_validation) do
      changeset
    else
      active_period_start =
        case get_field(changeset, :active_period_start) do
          %NaiveDateTime{} = naive ->
            DTHelpers.safe_datetime_from_naive(naive, "America/New_York")

          %DateTime{} = dt ->
            DateTime.shift_zone!(dt, "America/New_York")

          nil ->
            nil
        end

      recurrence_days = get_field(changeset, :recurrence_days) || []

      active_period_recurrence_is_valid_if_present(
        changeset,
        active_period_start,
        recurrence_days
      )
    end
  end

  defp remove_lingering_recurrence_values(changeset) do
    if get_field(changeset, :recurring) == true do
      changeset
    else
      changeset
      |> change(%{
        recurrence_days: [],
        recurrence_text: nil,
        recurrence_end_time: nil,
        recurrence_start_time: nil
      })
    end
  end

  defp cast_and_validate_active_periods(changeset, options) do
    if Keyword.get(options, :no_active_periods) do
      changeset
    else
      changeset
      |> cast_assoc(:active_period, required: false, with: &ActivePeriod.changeset/2)
      |> validate_length(:active_period, min: 1)
    end
  end

  defp cast_and_validate_informed_entities(changeset, options) do
    if Keyword.get(options, :no_informed_entities) do
      changeset
    else
      changeset
      |> cast_assoc(:informed_entity, required: true, with: &InformedEntity.changeset/2)
      |> validate_length(:informed_entity, min: 1)
    end
  end

  defp active_period_recurrence_is_valid_if_present(changeset, nil, _), do: changeset
  defp active_period_recurrence_is_valid_if_present(changeset, _, []), do: changeset

  defp active_period_recurrence_is_valid_if_present(
         changeset,
         active_period_start,
         recurrence_days
       ) do
    if Timex.weekday(active_period_start) in Enum.map(recurrence_days, &Timex.day_to_num/1) do
      changeset
    else
      add_error(
        changeset,
        :recurrence_days,
        "Alert start day must match a selected day of the week"
      )
    end
  end
end
