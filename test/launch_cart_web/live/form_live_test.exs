defmodule LaunchCartWeb.FormLiveTest do
  use LaunchCartWeb.ConnCase

  import Phoenix.LiveViewTest
  import LaunchCart.Factory

  @create_attrs %{name: "some name"}
  @update_attrs %{name: "some updated name"}
  @invalid_attrs %{name: nil}

  setup(%{conn: conn}) do
    user = insert(:user)
    conn = log_in_user(conn, user)
    %{user: user, conn: conn}
  end

  defp create_form(%{user: user}) do
    form = insert(:form, user: user)
    %{form: form}
  end

  describe "Index" do
    setup [:create_form]

    test "lists all forms for current user", %{conn: conn, form: form} do
      other_form = insert(:form, name: "Other form")
      {:ok, _index_live, html} = live(conn, Routes.form_index_path(conn, :index))

      assert html =~ "Forms"
      assert html =~ form.name
      refute html =~ other_form.name
    end

    test "shows response counts and notification summary", %{conn: conn, form: form} do
      insert(:form_response, form: form)
      insert(:form_response, form: form)
      insert(:form_email, form: form)
      {:ok, index_live, _html} = live(conn, Routes.form_index_path(conn, :index))

      assert index_live |> element("#form-#{form.id}") |> render() =~ "2 responses"
      assert index_live |> element("#form-#{form.id}") |> render() =~ "Emails 1 address"
    end

    test "shows a getting started callout when there are no forms", %{conn: conn, form: form} do
      LaunchCart.Forms.delete_form(form)
      {:ok, _index_live, html} = live(conn, Routes.form_index_path(conn, :index))

      assert html =~ "Create your first form"
    end

    test "saves new form and goes to its setup page", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, Routes.form_index_path(conn, :index))

      assert index_live |> element("a", "New Form") |> render_click() =~
               "New Form"

      assert_patch(index_live, Routes.form_index_path(conn, :new))

      assert index_live
             |> form("#form-form", form: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      {:ok, _, html} =
        index_live
        |> form("#form-form", form: @create_attrs)
        |> render_submit()
        |> follow_redirect(conn)

      assert html =~ "Form created!"
      assert html =~ "some name"
      assert html =~ "Add the form to your site"
    end

    test "updates form in listing", %{conn: conn, form: form} do
      {:ok, index_live, _html} = live(conn, Routes.form_index_path(conn, :index))

      assert index_live |> element("#form-#{form.id} a", "Rename") |> render_click() =~
               "Rename Form"

      assert_patch(index_live, Routes.form_index_path(conn, :edit, form))

      assert index_live
             |> form("#form-form", form: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      {:ok, _, html} =
        index_live
        |> form("#form-form", form: @update_attrs)
        |> render_submit()
        |> follow_redirect(conn, Routes.form_index_path(conn, :index))

      assert html =~ "Form renamed"
      assert html =~ "some updated name"
    end

    test "deletes form in listing", %{conn: conn, form: form} do
      {:ok, index_live, _html} = live(conn, Routes.form_index_path(conn, :index))

      assert index_live |> element("#form-#{form.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#form-#{form.id}")
    end

    test "deletes a form that has responses and notifications", %{conn: conn, form: form} do
      insert(:form_response, form: form)
      insert(:form_email, form: form)
      insert(:web_hook, form: form)
      {:ok, index_live, _html} = live(conn, Routes.form_index_path(conn, :index))

      assert index_live |> element("#form-#{form.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#form-#{form.id}")
    end
  end

  describe "Show" do
    setup [:create_form]

    test "displays form", %{conn: conn, form: form} do
      {:ok, _show_live, html} = live(conn, Routes.form_show_path(conn, :show, form))

      assert html =~ form.name
      assert html =~ "Add the form to your site"
      assert html =~ ~s(form-id="#{form.id}")
    end

    test "shows the response count", %{conn: conn, form: form} do
      insert(:form_response, form: form)
      {:ok, show_live, _html} = live(conn, Routes.form_show_path(conn, :show, form))

      assert show_live |> element("#view-responses") |> render() =~ "1"
    end

    test "reports validation errors when saving an invalid email", %{conn: conn, form: form} do
      {:ok, show_live, _html} = live(conn, Routes.form_show_path(conn, :show, form))

      render_hook(show_live, "save-form-email", %{"email" => ""})
      assert_push_event(show_live, "form-email-error", %{errors: ["Email can't be blank"]})
    end

    test "saves an email notification", %{conn: conn, form: form} do
      {:ok, show_live, _html} = live(conn, Routes.form_show_path(conn, :show, form))

      render_hook(show_live, "save-form-email", %{"email" => "someone@example.com", "subject" => "Hi"})
      assert_push_event(show_live, "saved-form-email", %{})
      assert [%{email: "someone@example.com"}] = LaunchCart.Forms.get_form!(form.id).form_emails
    end

    test "updates form within modal", %{conn: conn, form: form} do
      {:ok, show_live, _html} = live(conn, Routes.form_show_path(conn, :show, form))

      assert show_live |> element("a", "Rename") |> render_click() =~
               "Rename Form"

      assert_patch(show_live, Routes.form_show_path(conn, :edit, form))

      assert show_live
             |> form("#form-form", form: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      {:ok, _, html} =
        show_live
        |> form("#form-form", form: @update_attrs)
        |> render_submit()
        |> follow_redirect(conn, Routes.form_show_path(conn, :show, form))

      assert html =~ "Form renamed"
      assert html =~ "some updated name"
    end
  end
end
