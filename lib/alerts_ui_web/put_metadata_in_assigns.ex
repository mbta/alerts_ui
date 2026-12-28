defmodule AlertsUIWeb.PutMetadataInAssigns do
  @moduledoc """
    Makes the metadata available as an assign
  """

  def put_metadata_in_assigns(conn, _opts) do
    environment = AlertsUI.config(:environment_name)
    full_story_org_id = AlertsUI.config(:full_story_org_id, nil)
    sentry_org_slug = AlertsUI.config(:sentry_org_slug, nil)
    sentry_dsn = AlertsUI.config(:sentry_dsn, nil)

    %{
      conn
      | assigns:
          conn.assigns
          |> Map.merge(%{
            environment: environment,
            full_story_org_id: full_story_org_id,
            sentry_org_slug: sentry_org_slug,
            sentry_dsn: sentry_dsn
          })
    }
  end

  def on_mount(:default, _params, _session, socket) do
    {:cont, put_metadata_in_assigns(socket, %{})}
  end
end
