defmodule LaunchCartWeb.CommentSiteLiveTest do
  use LaunchCartWeb.ConnCase

  import Phoenix.LiveViewTest
  import LaunchCart.Factory

  alias LaunchCart.Comments
  alias LaunchCart.Comments.Comment

  @create_attrs %{name: "My blog", url: "https://myblog.com", requires_approval: true}
  @invalid_attrs %{name: nil, url: nil}

  setup(%{conn: conn}) do
    user = insert(:user)
    conn = log_in_user(conn, user)
    %{user: user, conn: conn}
  end

  defp create_comment_site(%{user: user}) do
    %{comment_site: insert(:comment_site, user: user)}
  end

  describe "Index" do
    test "shows a getting started callout when there are no sites", %{conn: conn} do
      {:ok, _live, html} = live(conn, Routes.comment_site_index_path(conn, :index))

      assert html =~ "Add comments to your website"
    end

    test "lists only the current user's sites with counts", %{conn: conn, user: user} do
      site = insert(:comment_site, user: user, requires_approval: true)
      insert(:comment, comment_site: site, approved: true)
      insert(:comment, comment_site: site, approved: false)
      other = insert(:comment_site, name: "Other comment_site")

      {:ok, live, html} = live(conn, Routes.comment_site_index_path(conn, :index))

      assert html =~ site.name
      refute html =~ other.name
      row = live |> element("#comment_site-#{site.id}") |> render()
      assert row =~ "2 comments"
      assert row =~ "1 to review"
    end

    test "adds a site and goes to its setup page", %{conn: conn} do
      {:ok, live, _html} = live(conn, Routes.comment_site_index_path(conn, :new))

      assert live
             |> form("#comment_site-form", comment_site: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      {:ok, _, html} =
        live
        |> form("#comment_site-form", comment_site: @create_attrs)
        |> render_submit()
        |> follow_redirect(conn)

      assert html =~ "Site added!"
      assert html =~ "My blog"
      assert html =~ "Add comments to your pages"
      assert [%{requires_approval: true}] = LaunchCart.CommentSites.list_comment_sites()
    end

    test "updates settings", %{conn: conn, user: user} do
      site = insert(:comment_site, user: user, requires_approval: false)
      {:ok, live, _html} = live(conn, Routes.comment_site_index_path(conn, :edit, site))

      {:ok, _, html} =
        live
        |> form("#comment_site-form", comment_site: %{name: "Renamed", requires_approval: true})
        |> render_submit()
        |> follow_redirect(conn, Routes.comment_site_index_path(conn, :index))

      assert html =~ "Settings saved"
      assert html =~ "Renamed"
      assert html =~ "Approval required"
    end

    test "deletes a site that has comments", %{conn: conn, user: user} do
      site = insert(:comment_site, user: user)
      insert(:comment, comment_site: site)
      {:ok, live, _html} = live(conn, Routes.comment_site_index_path(conn, :index))

      live |> element("#comment_site-#{site.id} a", "Delete") |> render_click()

      refute has_element?(live, "#comment_site-#{site.id}")
      assert LaunchCart.Repo.all(Comment) == []
    end
  end

  describe "Show" do
    setup [:create_comment_site]

    test "displays setup instructions", %{conn: conn, comment_site: comment_site} do
      {:ok, _live, html} = live(conn, Routes.comment_site_show_path(conn, :show, comment_site))

      assert html =~ comment_site.name
      assert html =~ ~s(site-id="#{comment_site.id}")
    end

    test "can't open someone else's site", %{conn: conn} do
      other = insert(:comment_site)

      assert_raise Ecto.NoResultsError, fn ->
        live(conn, Routes.comment_site_show_path(conn, :show, other))
      end
    end
  end

  describe "Moderation" do
    setup [:create_comment_site]

    test "defaults to comments awaiting review", %{conn: conn, comment_site: site} do
      pending = insert(:comment, comment_site: site, approved: false, comment: "Please approve me")
      insert(:comment, comment_site: site, approved: true, comment: "Already live")

      {:ok, live, html} = live(conn, Routes.comment_site_comments_path(conn, :index, site))

      assert html =~ pending.comment
      refute html =~ "Already live"

      live |> element("a", "Published") |> render_click()
      assert render(live) =~ "Already live"
    end

    test "approves comments", %{conn: conn, comment_site: site} do
      comment = insert(:comment, comment_site: site, approved: false)
      {:ok, live, _html} = live(conn, Routes.comment_site_comments_path(conn, :index, site))

      live |> element("#approve-comment-#{comment.id}") |> render_click()

      assert %Comment{approved: true} = Comments.get_comment!(comment.id)
      assert render(live) =~ "Comment published"
    end

    test "unpublishes and deletes comments", %{conn: conn, comment_site: site} do
      keep = insert(:comment, comment_site: site, approved: true)
      remove = insert(:comment, comment_site: site, approved: true)

      {:ok, live, _html} =
        live(conn, Routes.comment_site_comments_path(conn, :index, site, status: "all"))

      live |> element("#unpublish-comment-#{keep.id}") |> render_click()
      live |> element("#delete-comment-#{remove.id}") |> render_click()

      assert %Comment{approved: false} = Comments.get_comment!(keep.id)
      refute has_element?(live, "#comment-#{remove.id}")
    end

    test "shows new comments as they arrive", %{conn: conn, comment_site: site} do
      {:ok, live, html} = live(conn, Routes.comment_site_comments_path(conn, :index, site, status: "all"))
      assert html =~ "No comments yet"

      {:ok, _} =
        Comments.create_comment(%{
          comment_site_id: site.id,
          url: "https://example.com/post",
          author: "Visitor",
          comment: "Live update!"
        })

      assert render(live) =~ "Live update!"
    end

    test "can't moderate someone else's site", %{conn: conn} do
      other = insert(:comment_site)

      assert_raise Ecto.NoResultsError, fn ->
        live(conn, Routes.comment_site_comments_path(conn, :index, other))
      end
    end
  end
end
