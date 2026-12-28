defmodule AlertsUIWeb.ForceErrorLive do
  @moduledoc """
  LiveView for rendering a page with buttons that can trigger either a client or server error.

  Good for debugging error flows!
  """

  use AlertsUIWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: "Force an error")}
  end

  @impl true
  def handle_event("trigger_server_error", _params, _socket) do
    raise "Forcing a server side error!"
  end
end
