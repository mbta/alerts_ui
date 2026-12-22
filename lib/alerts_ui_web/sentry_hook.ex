defmodule AlertsUIWeb.SentryHook do
  import Phoenix.LiveView
  require Logger

  def on_mount(:default, _params, _session, socket) do
    if connected?(socket) do
      connect_params = get_connect_params(socket)
      fs_url = connect_params["fullstory_url"]
      Logger.info("Fullstory URL: #{fs_url}")

      # Attach user ID and Fullstory link to the LiveView process dictionary
      Sentry.Context.set_tags_context(%{
        fullstory_url: fs_url || "unavailable"
      })

      if current_user = socket.assigns[:current_user] do
        Sentry.Context.set_user_context(%{
          id: current_user.id,
          email: current_user.email
        })
      end
    end

    {:cont, socket}
  end
end
