defmodule LaunchCartWeb.CommentSiteLive.FormComponent do
  use LaunchCartWeb, :live_component

  alias LaunchCart.CommentSites

  @impl true
  def update(%{comment_site: comment_site} = assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign(:changeset, CommentSites.change_comment_site(comment_site))}
  end

  @impl true
  def handle_event("validate", %{"comment_site" => comment_site_params}, socket) do
    changeset =
      socket.assigns.comment_site
      |> CommentSites.change_comment_site(comment_site_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :changeset, changeset)}
  end

  def handle_event("save", %{"comment_site" => comment_site_params}, socket) do
    save_comment_site(socket, socket.assigns.action, comment_site_params)
  end

  defp save_comment_site(socket, :edit, comment_site_params) do
    case CommentSites.update_comment_site(socket.assigns.comment_site, comment_site_params) do
      {:ok, _comment_site} ->
        {:noreply,
         socket
         |> put_flash(:info, "Settings saved")
         |> push_navigate(to: socket.assigns.return_to)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :changeset, changeset)}
    end
  end

  defp save_comment_site(%{assigns: %{user_id: user_id}} = socket, :new, comment_site_params) do
    case CommentSites.create_comment_site(Map.put(comment_site_params, "user_id", user_id)) do
      {:ok, comment_site} ->
        {:noreply,
         socket
         |> put_flash(:info, "Site added! Follow the steps below to add comments to your pages.")
         |> push_navigate(to: Routes.comment_site_show_path(socket, :show, comment_site))}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :changeset, changeset)}
    end
  end
end
