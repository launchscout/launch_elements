defmodule LaunchCartWeb.FormLive.Show do
  use LaunchCartWeb, :live_view

  alias LaunchCart.Forms
  alias LaunchCart.Forms.Form
  alias LaunchCart.WebHooks
  alias LaunchCartWeb.Endpoint

  use LiveElements.CustomElementsHelpers

  custom_element(:web_hooks, events: ["save-web-hook", "delete-web-hook"])
  custom_element(:form_emails, events: ["save-form-email", "delete-form-email"])

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _, socket) do
    wsurl = Endpoint.url() |> String.replace("http:", "ws:") |> String.replace("https:", "wss:")
    form = Forms.get_form!(id)

    {:noreply,
     socket
     |> assign(:url, "#{wsurl}/socket")
     |> assign(:page_title, page_title(socket.assigns.live_action, form))
     |> assign(:response_count, Forms.count_form_responses(form.id))
     |> assign(:form, form)}
  end

  @impl true
  def handle_event("save-web-hook", %{"id" => web_hook_id} = attrs, socket)
      when web_hook_id not in [nil, ""] do
    web_hook_id
    |> WebHooks.get_web_hook!()
    |> WebHooks.update_web_hook(attrs)
    |> respond("web-hook", socket)
  end

  def handle_event("save-web-hook", attrs, %{assigns: %{form: %Form{id: form_id}}} = socket) do
    attrs
    |> Map.delete("id")
    |> Map.put("form_id", form_id)
    |> WebHooks.create_web_hook()
    |> respond("web-hook", socket)
  end

  def handle_event("save-form-email", %{"id" => form_email_id} = attrs, socket)
      when form_email_id not in [nil, ""] do
    form_email_id
    |> Forms.get_form_email!()
    |> Forms.update_form_email(attrs)
    |> respond("form-email", socket)
  end

  def handle_event("save-form-email", attrs, %{assigns: %{form: %Form{id: form_id}}} = socket) do
    attrs
    |> Map.delete("id")
    |> Map.put("form_id", form_id)
    |> Forms.create_form_email()
    |> respond("form-email", socket)
  end

  def handle_event("delete-form-email", %{"id" => form_email_id}, socket) do
    form_email_id
    |> Forms.get_form_email!()
    |> Forms.delete_form_email()
    |> respond("form-email", socket)
  end

  def handle_event("delete-web-hook", %{"id" => web_hook_id}, socket) do
    web_hook_id
    |> WebHooks.get_web_hook!()
    |> WebHooks.delete_web_hook()
    |> respond("web-hook", socket)
  end

  defp respond({:ok, record}, kind, %{assigns: %{form: %Form{id: form_id}}} = socket) do
    {:noreply,
     socket
     |> push_event("saved-#{kind}", record)
     |> assign(:form, Forms.get_form!(form_id))}
  end

  defp respond({:error, %Ecto.Changeset{} = changeset}, kind, socket) do
    {:noreply, push_event(socket, "#{kind}-error", %{errors: error_messages(changeset)})}
  end

  defp error_messages(changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(&LaunchCartWeb.ErrorHelpers.translate_error/1)
    |> Enum.flat_map(fn {field, messages} ->
      label = field |> to_string() |> String.replace("_", " ") |> String.capitalize()
      Enum.map(messages, &"#{label} #{&1}")
    end)
  end

  defp page_title(:show, form), do: form.name
  defp page_title(:edit, _form), do: "Rename Form"
end
