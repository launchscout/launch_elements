defmodule LaunchCart.CommentsTest do
  use LaunchCart.DataCase

  alias LaunchCart.Comments

  alias LaunchCart.Comments.Comment

  import LaunchCart.Factory

  @invalid_attrs %{author: nil, comment: nil, url: nil}

  test "list_comments/1 returns all approved comments for site" do
    comment_site = insert(:comment_site, requires_approval: true)

    comment = insert(:comment, approved: true, comment_site: comment_site, url: "http://foo.bar")

    unapproved_comment =
      insert(:comment, approved: false, comment_site: comment_site, url: "http://foo.bar")

    assert Comments.list_comments(comment_site.id, comment.url) |> Enum.map(& &1.id) ==
             [comment.id]
  end

  test "get_comment!/1 returns the comment with given id" do
    comment = insert(:comment)
    assert Comments.get_comment!(comment.id)
  end

  describe "create_comment" do
    setup do
      comment_site = insert(:comment_site)
      {:ok, %{comment_site: comment_site}}
    end

    test "create_comment/1 with valid data creates a comment", %{comment_site: comment_site} do
      valid_attrs = %{
        author: "some author",
        comment_site_id: comment_site.id,
        comment: "some comment",
        url: "some url"
      }

      assert {:ok, %Comment{} = comment} = Comments.create_comment(valid_attrs)
      assert comment.author == "some author"
      assert comment.comment == "some comment"
      assert comment.url == "some url"
    end

    test "create_comment/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Comments.create_comment(@invalid_attrs)
    end

    test "create_comment with site requiring approval" do
      comment_site = insert(:comment_site, requires_approval: true)
    end
  end

  test "update_comment/2 with valid data updates the comment" do
    comment = insert(:comment)

    update_attrs = %{
      author: "some updated author",
      comment: "some updated comment",
      url: "some updated url"
    }

    assert {:ok, %Comment{} = comment} = Comments.update_comment(comment, update_attrs)
    assert comment.author == "some updated author"
    assert comment.comment == "some updated comment"
    assert comment.url == "some updated url"
  end

  test "update_comment/2 with invalid data returns error changeset" do
    comment = insert(:comment)
    assert {:error, %Ecto.Changeset{}} = Comments.update_comment(comment, @invalid_attrs)
  end

  test "delete_comment/1 deletes the comment" do
    comment = insert(:comment)
    assert {:ok, %Comment{}} = Comments.delete_comment(comment)
    assert_raise Ecto.NoResultsError, fn -> Comments.get_comment!(comment.id) end
  end

  test "change_comment/1 returns a comment changeset" do
    comment = insert(:comment)
    assert %Ecto.Changeset{} = Comments.change_comment(comment)
  end

  describe "normalize_url/1" do
    test "drops fragments and tracking parameters but keeps other query params" do
      assert Comments.normalize_url("https://blog.dev/post#comments") == "https://blog.dev/post"

      assert Comments.normalize_url("https://blog.dev/post?utm_source=x&utm_medium=y&fbclid=z") ==
               "https://blog.dev/post"

      assert Comments.normalize_url("https://blog.dev/?p=123&utm_campaign=launch") ==
               "https://blog.dev/?p=123"
    end
  end

  test "comments from tracked links join the page's thread" do
    site = insert(:comment_site, requires_approval: false)

    {:ok, _} =
      Comments.create_comment(%{
        comment_site_id: site.id,
        url: "https://blog.dev/post?utm_source=newsletter",
        author: "Ann",
        comment: "Hi"
      })

    assert [%Comment{url: "https://blog.dev/post"}] =
             Comments.list_comments(site.id, "https://blog.dev/post#top")
  end

  describe "owner notifications" do
    import Swoosh.TestAssertions

    test "emails the site's owner about a new comment" do
      owner = insert(:user)
      site = insert(:comment_site, user: owner, name: "My blog", requires_approval: true)

      {:ok, _} =
        Comments.create_comment(%{
          comment_site_id: site.id,
          url: "https://blog.dev/post",
          author: "Ann",
          comment: "Hi"
        })

      assert_email_sent(fn email ->
        assert email.to == [{"", owner.email}]
        assert email.subject == "Comment to review on My blog"
        assert email.text_body =~ "Ann left a comment on https://blog.dev/post"
        assert email.text_body =~ "/comment_sites/#{site.id}/comments"
      end)
    end
  end

  test "delete_comment/1 notifies live comment threads" do
    comment = insert(:comment)
    Phoenix.PubSub.subscribe(LaunchCart.PubSub, "comments:#{comment.comment_site_id}")

    {:ok, _} = Comments.delete_comment(comment)

    assert_receive {:comment_deleted, %Comment{}}
  end

  test "list_comments_for_moderation/2 filters by status" do
    site = insert(:comment_site)
    pending = insert(:comment, comment_site: site, approved: false)
    published = insert(:comment, comment_site: site, approved: true)

    assert [%{id: id}] = Comments.list_comments_for_moderation(site.id, :pending)
    assert id == pending.id
    assert [%{id: id}] = Comments.list_comments_for_moderation(site.id, :published)
    assert id == published.id
    assert length(Comments.list_comments_for_moderation(site.id, :all)) == 2
    assert %{pending: 1, published: 1} = Comments.moderation_counts(site.id)
  end
end
