defmodule LaunchCartWeb.CommentSiteLive.Index do
  use LaunchCartWeb, :live_view

  alias LaunchCart.CommentSites
  alias LaunchCart.CommentSites.CommentSite

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    {:ok, assign(socket, :comment_sites, list_sites(user))}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(%{assigns: %{current_user: user}} = socket, :edit, %{"id" => id}) do
    socket
    |> assign(:page_title, "Comment Site Settings")
    |> assign(:comment_site, CommentSites.get_comment_site!(user, id))
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "Add Comments to a Site")
    |> assign(:comment_site, %CommentSite{})
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Comments")
    |> assign(:comment_site, nil)
  end

  @impl true
  def handle_event("delete", %{"id" => id}, %{assigns: %{current_user: user}} = socket) do
    {:ok, _} = user |> CommentSites.get_comment_site!(id) |> CommentSites.delete_comment_site()

    {:noreply, assign(socket, :comment_sites, list_sites(user))}
  end

  defp list_sites(user), do: CommentSites.list_comment_sites_with_counts(user)

  defp count_label(1, singular, _plural), do: "1 #{singular}"
  defp count_label(count, _singular, plural), do: "#{count} #{plural}"
end
