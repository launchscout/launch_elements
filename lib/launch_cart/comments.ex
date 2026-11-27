defmodule LaunchCart.Comments do
  @moduledoc """
  The Comments context.
  """

  import Ecto.Query, warn: false
  require Logger
  alias LaunchCart.CommentSites
  alias LaunchCart.CommentSites.CommentSite
  alias LaunchCart.Repo

  alias LaunchCart.Comments.{Comment, CommentEmail}

  alias LaunchCart.Mailer

  @doc """
  Returns the list of comments.

  ## Examples

      iex> list_comments()
      [%Comment{}, ...]

  """
  def list_comments(site_id, url) do
    url = normalize_url(url)

    from(c in Comment,
      where: c.comment_site_id == ^site_id and c.url == ^url and c.approved == true,
      order_by: {:desc, c.inserted_at}
    )
    |> Repo.all()
  end

  def list_comments(site_id) do
    from(c in Comment,
      where: c.comment_site_id == ^site_id,
      order_by: {:desc, c.inserted_at}
    )
    |> Repo.all()
  end

  @doc """
  Lists a site's comments for moderation. `status` is `:pending` (awaiting
  approval), `:published` or `:all`. Newest first.
  """
  def list_comments_for_moderation(site_id, status) do
    Comment
    |> where([c], c.comment_site_id == ^site_id)
    |> filter_status(status)
    |> order_by([c], desc: c.inserted_at, desc: c.id)
    |> Repo.all()
  end

  defp filter_status(query, :pending), do: where(query, [c], c.approved == false)
  defp filter_status(query, :published), do: where(query, [c], c.approved == true)
  defp filter_status(query, :all), do: query

  @doc "Returns `%{pending: n, published: n}` for a site."
  def moderation_counts(site_id) do
    from(c in Comment,
      where: c.comment_site_id == ^site_id,
      select: %{
        pending: filter(count(c.id), not c.approved),
        published: filter(count(c.id), c.approved)
      }
    )
    |> Repo.one()
  end

  @doc "Gets a comment, only if it belongs to the given comment site."
  def get_site_comment!(site_id, comment_id) do
    Repo.one!(from c in Comment, where: c.id == ^comment_id and c.comment_site_id == ^site_id)
  end

  # Query parameters that only track where a visitor came from. Dropping them
  # (and any #fragment) keeps every visitor on the same comment thread.
  @tracking_params ~w(fbclid gclid dclid msclkid mc_cid mc_eid _ga)

  @doc """
  Normalizes a page URL for matching comment threads: removes the `#fragment`
  and tracking parameters (`utm_*`, `fbclid`, ...). Other query parameters
  are kept, since some sites use them to select the page (e.g. `?p=123`).
  """
  def normalize_url(url) when is_binary(url) do
    uri = URI.parse(url)

    query =
      case uri.query do
        nil ->
          nil

        query ->
          query
          |> URI.query_decoder()
          |> Enum.reject(fn {key, _} -> String.starts_with?(key, "utm_") or key in @tracking_params end)
          |> case do
            [] -> nil
            params -> URI.encode_query(params)
          end
      end

    URI.to_string(%URI{uri | fragment: nil, query: query})
  end

  def normalize_url(url), do: url

  @doc """
  Gets a single comment.

  Raises `Ecto.NoResultsError` if the Comment does not exist.

  ## Examples

      iex> get_comment!(123)
      %Comment{}

      iex> get_comment!(456)
      ** (Ecto.NoResultsError)

  """
  def get_comment!(id), do: Repo.get!(Comment, id)

  @doc """
  Creates a comment.

  ## Examples

      iex> create_comment(%{field: value})
      {:ok, %Comment{}}

      iex> create_comment(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_comment(attrs \\ %{}) do
    %Comment{}
    |> Comment.changeset(attrs |> normalize_url_attr() |> maybe_approve_comment())
    |> Repo.insert()
    |> case do
      {:ok, comment} ->
        Phoenix.PubSub.broadcast(
          LaunchCart.PubSub,
          "comments:#{comment.comment_site_id}",
          {:comment_created, comment}
        )

        notify_owner(comment)
        {:ok, comment}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Updates a comment.

  ## Examples

      iex> update_comment(comment, %{field: new_value})
      {:ok, %Comment{}}

      iex> update_comment(comment, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_comment(%Comment{} = comment, attrs) do
    comment
    |> Comment.changeset(attrs)
    |> Repo.update()
    |> case do
      {:ok, comment} ->
        Phoenix.PubSub.broadcast(
          LaunchCart.PubSub,
          "comments:#{comment.comment_site_id}",
          {:comment_updated, comment}
        )
        {:ok, comment}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Deletes a comment.

  ## Examples

      iex> delete_comment(comment)
      {:ok, %Comment{}}

      iex> delete_comment(comment)
      {:error, %Ecto.Changeset{}}

  """
  def delete_comment(%Comment{} = comment) do
    with {:ok, comment} <- Repo.delete(comment) do
      Phoenix.PubSub.broadcast(
        LaunchCart.PubSub,
        "comments:#{comment.comment_site_id}",
        {:comment_deleted, comment}
      )

      {:ok, comment}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking comment changes.

  ## Examples

      iex> change_comment(comment)
      %Ecto.Changeset{data: %Comment{}}

  """
  def change_comment(%Comment{} = comment, attrs \\ %{}) do
    Comment.changeset(comment, attrs)
  end

  defp normalize_url_attr(%{"url" => url} = attrs), do: %{attrs | "url" => normalize_url(url)}
  defp normalize_url_attr(%{url: url} = attrs), do: %{attrs | url: normalize_url(url)}
  defp normalize_url_attr(attrs), do: attrs

  # Emails the site's owner about a new comment. Best effort: a mail failure
  # is logged and never stops the comment from being saved.
  defp notify_owner(%Comment{comment_site_id: site_id} = comment) do
    site = CommentSite |> Repo.get!(site_id) |> Repo.preload(:user)

    with %{email: email} when is_binary(email) <- site.user,
         {:ok, _} <- comment |> CommentEmail.comment_added(site, email) |> Mailer.deliver() do
      :ok
    else
      error ->
        Logger.warning("Comment #{comment.id}: owner notification not sent: #{inspect(error)}")
        :error
    end
  rescue
    exception ->
      Logger.warning("Comment #{comment.id}: owner notification failed: #{Exception.message(exception)}")
      :error
  end

  defp maybe_approve_comment(%{"comment_site_id" => comment_site_id} = attrs),
    do: Map.put(attrs, "approved", approved?(comment_site_id))

  defp maybe_approve_comment(%{comment_site_id: comment_site_id} = attrs),
    do: Map.put(attrs, :approved, approved?(comment_site_id))

  defp maybe_approve_comment(attrs), do: attrs

  defp approved?(comment_site_id) do
    case CommentSites.get_comment_site!(comment_site_id) do
      %CommentSite{requires_approval: false} -> true
      _ -> false
    end
  end
end
