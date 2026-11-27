defmodule LaunchCart.CommentSites do
  @moduledoc """
  The CommentSites context.
  """

  import Ecto.Query, warn: false
  alias LaunchCart.Repo

  alias LaunchCart.CommentSites.CommentSite
  alias LaunchCart.Accounts.User

  @doc """
  Returns the list of comment_sites.

  ## Examples

      iex> list_comment_sites()
      [%CommentSite{}, ...]

  """
  def list_comment_sites do
    Repo.all(CommentSite)
  end

  def list_comment_sites(%User{id: user_id}) do
    Repo.all(from comment_site in CommentSite, where: comment_site.user_id == ^user_id)
  end

  @doc """
  Lists a user's comment sites with `comment_count` and `pending_count`
  (comments not yet approved) filled in.
  """
  def list_comment_sites_with_counts(%User{id: user_id}) do
    counts =
      from c in LaunchCart.Comments.Comment,
        group_by: c.comment_site_id,
        select: %{
          comment_site_id: c.comment_site_id,
          total: count(c.id),
          pending: filter(count(c.id), not c.approved)
        }

    Repo.all(
      from site in CommentSite,
        where: site.user_id == ^user_id,
        left_join: c in subquery(counts),
        on: c.comment_site_id == site.id,
        order_by: [asc: site.name],
        select_merge: %{
          comment_count: coalesce(c.total, 0),
          pending_count:
            fragment("CASE WHEN ? THEN ? ELSE 0 END", site.requires_approval, coalesce(c.pending, 0))
        }
    )
  end

  @doc """
  Gets a single comment_site.

  Raises `Ecto.NoResultsError` if the Comment site does not exist.

  ## Examples

      iex> get_comment_site!(123)
      %CommentSite{}

      iex> get_comment_site!(456)
      ** (Ecto.NoResultsError)

  """
  def get_comment_site!(id), do: Repo.get!(CommentSite, id) |> Repo.preload([:comments])

  @doc """
  Gets a comment site owned by `user`. Raises `Ecto.NoResultsError` (a 404)
  for sites that don't exist or belong to someone else.
  """
  def get_comment_site!(%User{id: user_id}, id) do
    Repo.one!(from site in CommentSite, where: site.id == ^id and site.user_id == ^user_id)
  end

  @doc """
  Creates a comment_site.

  ## Examples

      iex> create_comment_site(%{field: value})
      {:ok, %CommentSite{}}

      iex> create_comment_site(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_comment_site(attrs \\ %{}) do
    %CommentSite{}
    |> CommentSite.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a comment_site.

  ## Examples

      iex> update_comment_site(comment_site, %{field: new_value})
      {:ok, %CommentSite{}}

      iex> update_comment_site(comment_site, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_comment_site(%CommentSite{} = comment_site, attrs) do
    comment_site
    |> CommentSite.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a comment_site.

  ## Examples

      iex> delete_comment_site(comment_site)
      {:ok, %CommentSite{}}

      iex> delete_comment_site(comment_site)
      {:error, %Ecto.Changeset{}}

  """
  def delete_comment_site(%CommentSite{id: site_id} = comment_site) do
    Ecto.Multi.new()
    |> Ecto.Multi.delete_all(
      :comments,
      from(c in LaunchCart.Comments.Comment, where: c.comment_site_id == ^site_id)
    )
    |> Ecto.Multi.delete(:comment_site, comment_site)
    |> Repo.transaction()
    |> case do
      {:ok, %{comment_site: comment_site}} -> {:ok, comment_site}
      {:error, _step, reason, _changes} -> {:error, reason}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking comment_site changes.

  ## Examples

      iex> change_comment_site(comment_site)
      %Ecto.Changeset{data: %CommentSite{}}

  """
  def change_comment_site(%CommentSite{} = comment_site, attrs \\ %{}) do
    CommentSite.changeset(comment_site, attrs)
  end
end
