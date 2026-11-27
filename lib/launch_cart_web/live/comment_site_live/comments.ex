defmodule LaunchCartWeb.CommentSiteLive.Comments do
  use LaunchCartWeb, :live_view

  alias LaunchCart.{Comments, CommentSites}

  @statuses %{"pending" => :pending, "published" => :published, "all" => :all}

  @impl true
  def mount(%{"id" => id}, _session, %{assigns: %{current_user: user}} = socket) do
    comment_site = CommentSites.get_comment_site!(user, id)

    if connected?(socket) do
      Phoenix.PubSub.subscribe(LaunchCart.PubSub, "comments:#{comment_site.id}")
    end

    {:ok, assign(socket, comment_site: comment_site, page_title: "Comments · #{comment_site.name}")}
  end

  @impl true
  def handle_params(params, _url, socket) do
    counts = Comments.moderation_counts(socket.assigns.comment_site.id)

    status =
      Map.get(@statuses, params["status"]) ||
        if counts.pending > 0, do: :pending, else: :all

    {:noreply, socket |> assign(status: status, counts: counts) |> load_comments()}
  end

  @impl true
  def handle_event("approve", %{"id" => id}, socket), do: update_comment(socket, id, true)
  def handle_event("unpublish", %{"id" => id}, socket), do: update_comment(socket, id, false)

  def handle_event("delete", %{"id" => id}, socket) do
    {:ok, _} = socket |> site_comment!(id) |> Comments.delete_comment()
    {:noreply, socket |> put_flash(:info, "Comment deleted") |> refresh()}
  end

  # New, changed or deleted comments from visitors or other admin tabs.
  @impl true
  def handle_info({event, _comment}, socket)
      when event in [:comment_created, :comment_updated, :comment_deleted] do
    {:noreply, refresh(socket)}
  end

  defp update_comment(socket, id, approved) do
    {:ok, _} = socket |> site_comment!(id) |> Comments.update_comment(%{approved: approved})
    message = if approved, do: "Comment published", else: "Comment unpublished"
    {:noreply, socket |> put_flash(:info, message) |> refresh()}
  end

  defp site_comment!(socket, id), do: Comments.get_site_comment!(socket.assigns.comment_site.id, id)

  defp refresh(socket) do
    socket
    |> assign(:counts, Comments.moderation_counts(socket.assigns.comment_site.id))
    |> load_comments()
  end

  defp load_comments(%{assigns: %{comment_site: site, status: status}} = socket) do
    assign(socket, :comments, Comments.list_comments_for_moderation(site.id, status))
  end

  defp format_time(%NaiveDateTime{} = time), do: Calendar.strftime(time, "%b %-d, %Y at %-I:%M %p UTC")

  defp tab_path(socket, site, status),
    do: Routes.comment_site_comments_path(socket, :index, site, status: status)

  defp empty_message(:pending), do: "Nothing to review. You're all caught up!"
  defp empty_message(:published), do: "No published comments yet."
  defp empty_message(:all), do: "No comments yet. Once people comment on your site, they'll show up here."
end
