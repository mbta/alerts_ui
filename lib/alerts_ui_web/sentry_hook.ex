defmodule AlertsUIWeb.SentryHook do
  @moduledoc """
  Hook to add the user context and Fullstory URL to sentry
  """
  import Phoenix.LiveView

  def on_mount(:default, _params, _session, socket) do
    if connected?(socket) do
      connect_params = get_connect_params(socket)
      fs_url = connect_params["fullstory_url"]

      set_sentry_context(socket, fs_url)

      # FS initializes async. We use Hooks.FullstorySync to call this event when the FS URL is ready
      # and then we can pass it to the sentry context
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
