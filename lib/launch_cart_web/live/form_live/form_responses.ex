defmodule LaunchCartWeb.FormLive.FormResponses do
  use LaunchCartWeb, :live_view

  alias LaunchCart.Forms

  # Fields people commonly put first on a form; shown as the leading columns.
  @leading_fields ~w(name first_name last_name full_name email phone)

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _, socket) do
    form = Forms.get_form!(id)
    responses = Forms.get_form_responses!(id)

    {:noreply,
     socket
     |> assign(:page_title, "Responses · #{form.name}")
     |> assign(:form, form)
     |> assign(:form_responses, responses)
     |> assign(:columns, columns(responses))}
  end

  defp columns(responses) do
    responses
    |> Enum.flat_map(&Map.keys(&1.response))
    |> Enum.uniq()
    |> Enum.sort_by(fn key ->
      case Enum.find_index(@leading_fields, &(&1 == String.downcase(key))) do
        nil -> {1, key}
        index -> {0, index}
      end
    end)
  end

  defp column_label(key) do
    key |> String.replace(["_", "-"], " ") |> String.capitalize()
  end

  defp format_value(nil), do: ""
  defp format_value(value) when is_binary(value), do: value
  defp format_value(value), do: Jason.encode!(value)

  defp format_time(%NaiveDateTime{} = time) do
    Calendar.strftime(time, "%b %-d, %Y at %-I:%M %p UTC")
  end
end
