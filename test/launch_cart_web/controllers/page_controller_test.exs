defmodule LaunchCartWeb.PageControllerTest do
  use LaunchCartWeb.ConnCase

  import LaunchCart.Factory

  describe "GET / when logged out" do
    test "shows the elements overview", %{conn: conn} do
      html = conn |> get("/") |> html_response(200)

      assert html =~ "Add forms, comments and more"
      assert html =~ "Get started free"
      assert html =~ "launch-form"
      assert html =~ "launch-comments"
      assert html =~ "launch-cart"
    end
  end

  describe "GET / when logged in" do
    setup %{conn: conn} do
      user = insert(:user)
      %{user: user, conn: log_in_user(conn, user)}
    end

    test "shows onboarding actions when the user has nothing yet", %{conn: conn} do
      html = conn |> get("/") |> html_response(200)

      assert html =~ "Your Launch Elements"
      assert html =~ "Create your first form"
      assert html =~ "Add comments to a site"
      assert html =~ "Set up a store"
    end

    test "lists the user's own forms, comment sites and stores", %{conn: conn, user: user} do
      form = insert(:form, user: user, name: "Contact us")
      insert(:form_response, form: form)
      site = insert(:comment_site, user: user, name: "My blog", requires_approval: true)
      insert(:comment, comment_site: site, approved: true)
      insert(:comment, comment_site: site, approved: false)
      insert(:store, user: user, name: "Sock shop")
      insert(:form, name: "Someone else's form")

      html = conn |> get("/") |> html_response(200)

      assert html =~ "Contact us"
      assert html =~ "1 response"
      assert html =~ "My blog"
      assert html =~ "2 comments"
      assert html =~ "1 to review"
      assert html =~ "Sock shop"
      refute html =~ "Someone else&#39;s form"
    end
  end

  describe "GET /usage_docs" do
    test "documents every element", %{conn: conn} do
      html = conn |> get("/usage_docs") |> html_response(200)

      for section <- ~w(launch-form launch-comments launch-cart form-recaptcha comments-moderation css-parts) do
        assert html =~ ~s(id="#{section}"), "missing docs section ##{section}"
      end

      assert html =~ ~s(slot="success")
      assert html =~ ~s(slot="approval-notice")
      assert html =~ ~s(slot="checkout-complete")
    end
  end
end
