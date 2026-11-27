defmodule LaunchCartWeb.Features.LaunchCommentsTest do
  use PhoenixTest.Playwright.Case, async: false

  import LaunchCart.Factory

  alias LaunchCart.Repo
  alias LaunchCart.CommentSites
  alias LaunchCart.Comments
  alias LaunchCartWeb.Endpoint
  alias LaunchCartWeb.Router.Helpers, as: Routes

  setup do
    comment_site = insert(:comment_site, requires_approval: false)
    {:ok, %{comment_site: comment_site}}
  end

  defp add_comment(conn, author, text) do
    conn
    |> fill_in("Author", with: author)
    |> fill_in("Comment", with: text)
    |> click_button("Add Comment")
  end

  test "adds a comment", %{conn: conn, comment_site: comment_site} do
    conn
    |> visit("/fake_comment_site/#{comment_site.id}")
    |> add_comment("Bob", "Has sumpin to say")
    |> assert_has("[part=comment-text]", text: "Has sumpin to say")

    assert %{comments: [%{comment: "Has sumpin to say", author: "Bob"}]} =
             CommentSites.get_comment_site!(comment_site.id) |> Repo.preload(:comments)
  end

  test "comments can require approval", %{conn: conn} do
    comment_site = insert(:comment_site, requires_approval: true)

    conn
    |> visit("/fake_comment_site/#{comment_site.id}")
    |> assert_has("launch-comments", text: "Your comments will appear after approval")
    |> add_comment("Bob", "Has sumpin to say")
    |> assert_has("[part=author-input]", value: "")
    |> refute_has("[part=comment-text]", text: "Has sumpin to say")

    assert %{comments: [%{comment: "Has sumpin to say", author: "Bob", approved: false}]} =
             CommentSites.get_comment_site!(comment_site.id) |> Repo.preload(:comments)
  end

  test "comments appear as they are approved", %{conn: conn} do
    comment_site = insert(:comment_site, requires_approval: true)

    conn =
      conn
      |> visit("/fake_comment_site/#{comment_site.id}")
      |> add_comment("Bob", "Has sumpin to say")
      |> assert_has("[part=author-input]", value: "")
      |> refute_has("[part=comment-text]", text: "Has sumpin to say")

    %{comments: [comment]} =
      CommentSites.get_comment_site!(comment_site.id) |> Repo.preload(:comments)

    {:ok, _} = Comments.update_comment(comment, %{approved: true})

    assert_has(conn, "[part=comment-text]", text: "Has sumpin to say")
  end

  test "sees new comments as they are created", %{conn: conn, comment_site: comment_site} do
    conn =
      conn
      |> visit("/fake_comment_site/#{comment_site.id}")
      |> assert_has("[part=form]")

    {:ok, _comment} =
      Comments.create_comment(%{
        comment_site_id: comment_site.id,
        url: Routes.page_url(Endpoint, :fake_comment_site, comment_site.id),
        author: "Yo Mamma",
        comment: "is so great that you are lucky to have her."
      })

    assert_has(conn, "[part=comment-text]", text: "is so great")
  end

  test "sees comments for current page url only", %{conn: conn, comment_site: comment_site} do
    conn =
      conn
      |> visit("/fake_comment_site/#{comment_site.id}")
      |> assert_has("[part=form]")

    {:ok, _comment} =
      Comments.create_comment(%{
        comment_site_id: comment_site.id,
        url: Routes.page_url(Endpoint, :fake_comment_site, comment_site.id),
        author: "Yo Mamma",
        comment: "is so great that you are lucky to have her."
      })

    {:ok, _comment} =
      Comments.create_comment(%{
        comment_site_id: comment_site.id,
        url: "http://foo.bar/dad",
        author: "Yo Daddy",
        comment: "is pretty good."
      })

    conn
    |> assert_has("[part=comment-text]", text: "is so great")
    |> refute_has("[part=comment-text]", text: "is pretty good")
  end
end
