defmodule LaunchCartWeb.FormLive.Index do
  use LaunchCartWeb, :live_view

  alias LaunchCart.Forms
  alias LaunchCart.Forms.Form

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    {:ok, assign(socket, :forms, list_forms(user))}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    socket
    |> assign(:page_title, "Rename Form")
    |> assign(:form, Forms.get_form!(id))
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Form")
    |> assign(:form, %Form{})
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Forms")
    |> assign(:form, nil)
  end

  @impl true
  def handle_event("delete", %{"id" => id}, %{assigns: %{current_user: user}} = socket) do
    form = Forms.get_form!(id)
    {:ok, _} = Forms.delete_form(form)

    {:noreply, assign(socket, :forms, list_forms(user))}
  end

  defp list_forms(user) do
    Forms.list_forms(user)
  end

  defp pluralize(count, singular, plural \\ nil)
  defp pluralize(1, singular, _plural), do: "1 #{singular}"
  defp pluralize(count, singular, plural), do: "#{count} #{plural || singular <> "s"}"

  defp destinations_summary(%Form{form_emails: emails, web_hooks: hooks}) do
    emails = length(emails)
    hooks = length(hooks)

    case {emails, hooks} do
      {0, 0} -> "No notifications set up"
      {e, 0} -> "Emails #{pluralize(e, "address", "addresses")}"
      {0, h} -> "Sends to #{pluralize(h, "webhook")}"
      {e, h} -> "Emails #{pluralize(e, "address", "addresses")}, sends to #{pluralize(h, "webhook")}"
    end
  end
end
