defmodule AlertsUIWeb.SentryHook do
  import Phoenix.LiveView
  require Logger

  def on_mount(:default, _params, _session, socket) do
    if connected?(socket) do
      connect_params = get_connect_params(socket)
      fs_url = connect_params["fullstory_url"]
      Logger.info("Fullstory URL: #{fs_url}")

      set_sentry_context(socket, fs_url)

      # FS initializes async, so this handles the event when FS is initialized (Hooks.FullstorySync)
      socket =
        attach_hook(socket, :fullstory_sync, :handle_event, fn
          "set_fullstory_url", %{"url" => url}, socket ->
            set_sentry_context(socket, url)
            {:halt, socket}

          _event, _params, socket ->
            {:cont, socket}
        end)

      {:cont, socket}
    else
      {:cont, socket}
    end
  end

  defp set_sentry_context(socket, fs_url) do
    Logger.info("Setting sentry context with fs url #{fs_url}")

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
end
