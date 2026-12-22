defmodule AlertsUIWeb.PutMetadataInAssigns do
  @moduledoc """
    Makes the metadata available as an assign
  """

  def put_metadata_in_assigns(conn, _opts) do
    environment = AlertsUI.config(:environment_name)
    full_story_org_id = Application.get_env(:alerts_ui, :full_story_org_id)
    sentry_org_slug = Application.get_env(:alerts_ui, :sentry_org_slug)
    sentry_dsn = Application.get_env(:alerts_ui, :sentry_dsn)
    sentry_env = Application.get_env(:alerts_ui, :sentry_env)

    %{
      conn
      | assigns:
          conn.assigns
          |> Map.merge(%{
            environment: environment,
            full_story_org_id: full_story_org_id,
            sentry_org_slug: sentry_org_slug,
            sentry_dsn: sentry_dsn,
            sentry_env: sentry_env
          })
    }
  end

  def on_mount(:default, _params, _session, socket) do
    {:cont, put_metadata_in_assigns(socket, %{})}
  end
end
