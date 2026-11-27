defmodule LaunchCartWeb.CommentSiteLive.Show do
  use LaunchCartWeb, :live_view

  alias LaunchCart.{Comments, CommentSites}
  alias LaunchCartWeb.Endpoint

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _, %{assigns: %{current_user: user}} = socket) do
    wsurl = Endpoint.url() |> String.replace("http:", "ws:") |> String.replace("https:", "wss:")
    comment_site = CommentSites.get_comment_site!(user, id)

    {:noreply,
     socket
     |> assign(:url, "#{wsurl}/socket")
     |> assign(:page_title, page_title(socket.assigns.live_action, comment_site))
     |> assign(:counts, Comments.moderation_counts(comment_site.id))
     |> assign(:comment_site, comment_site)}
  end

  defp page_title(:show, comment_site), do: comment_site.name
  defp page_title(:edit, _comment_site), do: "Comment Site Settings"
end
