defmodule LaunchCart.Forms do
  @moduledoc """
  The Forms context.
  """

  import Ecto.Query, warn: false
  require Logger
  alias LaunchCart.Repo

  alias LaunchCart.Forms.{Form, FormEmail, FormMailer, FormResponse}
  alias LaunchCart.Accounts.User
  alias LaunchCart.WebHooks.WebHook

  @doc """
  Returns the list of forms.

  ## Examples

      iex> list_forms()
      [%Form{}, ...]

  """
  def list_forms do
    Repo.all(Form)
  end

  def list_forms(%User{id: user_id}) do
    response_counts =
      from r in FormResponse,
        group_by: r.form_id,
        select: %{form_id: r.form_id, count: count(r.id)}

    Repo.all(
      from form in Form,
        where: form.user_id == ^user_id,
        left_join: rc in subquery(response_counts),
        on: rc.form_id == form.id,
        order_by: [asc: form.name],
        preload: [:web_hooks, :form_emails],
        select_merge: %{response_count: coalesce(rc.count, 0)}
    )
  end

  @doc """
  Gets a single form.

  Raises `Ecto.NoResultsError` if the Form does not exist.

  ## Examples

      iex> get_form!(123)
      %Form{}

      iex> get_form!(456)
      ** (Ecto.NoResultsError)

  """
  def get_form!(id), do: Repo.get!(Form, id) |> Repo.preload([:web_hooks, :form_emails])

  def get_form_responses!(id) do
    Repo.all(
      from form_response in FormResponse,
        where: form_response.form_id == ^id,
        order_by: [desc: form_response.inserted_at, desc: form_response.id]
    )
  end

  def count_form_responses(form_id) do
    Repo.aggregate(from(r in FormResponse, where: r.form_id == ^form_id), :count)
  end

  @doc """
  Creates a form.

  ## Examples

      iex> create_form(%{field: value})
      {:ok, %Form{}}

      iex> create_form(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_form(attrs \\ %{}) do
    %Form{}
    |> Form.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a form.

  ## Examples

      iex> update_form(form, %{field: new_value})
      {:ok, %Form{}}

      iex> update_form(form, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_form(%Form{} = form, attrs) do
    form
    |> Form.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a form.

  ## Examples

      iex> delete_form(form)
      {:ok, %Form{}}

      iex> delete_form(form)
      {:error, %Ecto.Changeset{}}

  """
  def delete_form(%Form{id: form_id} = form) do
    Ecto.Multi.new()
    |> Ecto.Multi.delete_all(:responses, from(r in FormResponse, where: r.form_id == ^form_id))
    |> Ecto.Multi.delete_all(:form_emails, from(e in FormEmail, where: e.form_id == ^form_id))
    |> Ecto.Multi.delete_all(:web_hooks, from(w in WebHook, where: w.form_id == ^form_id))
    |> Ecto.Multi.delete(:form, form)
    |> Repo.transaction()
    |> case do
      {:ok, %{form: form}} -> {:ok, form}
      {:error, _step, reason, _changes} -> {:error, reason}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking form changes.

  ## Examples

      iex> change_form(form)
      %Ecto.Changeset{data: %Form{}}

  """
  def change_form(%Form{} = form, attrs \\ %{}) do
    Form.changeset(form, attrs)
  end

  alias LaunchCart.Forms.FormResponse

  @doc """
  Returns the list of form_responses.

  ## Examples

      iex> list_form_responses()
      [%FormResponse{}, ...]

  """
  def list_form_responses do
    Repo.all(FormResponse)
  end

  @doc """
  Gets a single form_response.

  Raises `Ecto.NoResultsError` if the Form response does not exist.

  ## Examples

      iex> get_form_response!(123)
      %FormResponse{}

      iex> get_form_response!(456)
      ** (Ecto.NoResultsError)

  """
  def get_form_response!(id), do: Repo.get!(FormResponse, id)

  @doc """
  Creates a form_response.

  ## Examples

      iex> create_form_response(%{field: value})
      {:ok, %FormResponse{}}

      iex> create_form_response(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_form_response(attrs \\ %{}) do
    %FormResponse{}
    |> FormResponse.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a form_response.

  ## Examples

      iex> update_form_response(form_response, %{field: new_value})
      {:ok, %FormResponse{}}

      iex> update_form_response(form_response, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_form_response(%FormResponse{} = form_response, attrs) do
    form_response
    |> FormResponse.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a form_response.

  ## Examples

      iex> delete_form_response(form_response)
      {:ok, %FormResponse{}}

      iex> delete_form_response(form_response)
      {:error, %Ecto.Changeset{}}

  """
  def delete_form_response(%FormResponse{} = form_response) do
    Repo.delete(form_response)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking form_response changes.

  ## Examples

      iex> change_form_response(form_response)
      %Ecto.Changeset{data: %FormResponse{}}

  """
  def change_form_response(%FormResponse{} = form_response, attrs \\ %{}) do
    FormResponse.changeset(form_response, attrs)
  end

  def submit_response(%Form{web_hooks: %Ecto.Association.NotLoaded{}} = form, response) do
    form |> preload() |> submit_response(response)
  end

  def submit_response(%Form{form_emails: %Ecto.Association.NotLoaded{}} = form, response) do
    form |> preload() |> submit_response(response)
  end

  def submit_response(%Form{id: form_id, web_hooks: web_hooks, form_emails: form_emails}, response) do
    with {:ok, form_response} <- create_form_response(%{form_id: form_id, response: response}) do
      # The response is saved at this point. Notifications are best effort:
      # one failing webhook or email must not block the others or the visitor.
      Enum.each(web_hooks, &deliver(:web_hook, &1, fn -> send_web_hook(&1, response) end))
      Enum.each(form_emails, &deliver(:email, &1, fn -> send_email(&1, response) end))
      {:ok, form_response}
    end
  end

  @web_hook_timeouts [connect_options: [timeout: 5_000], receive_timeout: 10_000]

  defp send_web_hook(%WebHook{url: url}, response) do
    case Req.post(url, [json: response, retry: false] ++ @web_hook_timeouts) do
      {:ok, %Req.Response{status: status}} when status in 200..299 -> :ok
      {:ok, %Req.Response{status: status}} -> {:error, "responded with HTTP #{status}"}
      {:error, exception} -> {:error, Exception.message(exception)}
    end
  end

  defp send_email(form_email, response) do
    case FormMailer.send_response_email(form_email, response) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end

  defp deliver(kind, %{id: id, form_id: form_id} = target, send) do
    case send.() do
      :ok -> :ok
      {:error, reason} -> log_failure(kind, id, form_id, target, reason)
    end
  rescue
    exception -> log_failure(kind, id, form_id, target, Exception.message(exception))
  end

  defp log_failure(kind, id, form_id, target, reason) do
    destination =
      case target do
        %WebHook{url: url} -> url
        %FormEmail{email: email} -> email
      end

    Logger.warning(
      "Form #{form_id}: #{kind} #{id} to #{destination} failed: #{reason}",
      form_id: form_id
    )

    {:error, reason}
  end

  defp preload(%Form{} = form), do: Repo.preload(form, [:web_hooks, :form_emails])

  @doc """
  Returns the list of form_emails.

  ## Examples

      iex> list_form_emails()
      [%FormEmail{}, ...]

  """
  def list_form_emails do
    Repo.all(FormEmail)
  end

  @doc """
  Gets a single form_email.

  Raises `Ecto.NoResultsError` if the Form email does not exist.

  ## Examples

      iex> get_form_email!(123)
      %FormEmail{}

      iex> get_form_email!(456)
      ** (Ecto.NoResultsError)

  """
  def get_form_email!(id), do: Repo.get!(FormEmail, id)

  @doc """
  Creates a form_email.

  ## Examples

      iex> create_form_email(%{field: value})
      {:ok, %FormEmail{}}

      iex> create_form_email(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_form_email(attrs \\ %{}) do
    %FormEmail{}
    |> FormEmail.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a form_email.

  ## Examples

      iex> update_form_email(form_email, %{field: new_value})
      {:ok, %FormEmail{}}

      iex> update_form_email(form_email, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_form_email(%FormEmail{} = form_email, attrs) do
    form_email
    |> FormEmail.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a form_email.

  ## Examples

      iex> delete_form_email(form_email)
      {:ok, %FormEmail{}}

      iex> delete_form_email(form_email)
      {:error, %Ecto.Changeset{}}

  """
  def delete_form_email(%FormEmail{} = form_email) do
    Repo.delete(form_email)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking form_email changes.

  ## Examples

      iex> change_form_email(form_email)
      %Ecto.Changeset{data: %FormEmail{}}

  """
  def change_form_email(%FormEmail{} = form_email, attrs \\ %{}) do
    FormEmail.changeset(form_email, attrs)
  end
end
