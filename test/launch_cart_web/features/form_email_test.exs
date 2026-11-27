defmodule LaunchCartWeb.Features.FormEmailTest do
  use PhoenixTest.Playwright.Case, async: false

  import LaunchCart.Factory
  import LaunchCartWeb.FeatureHelpers

  alias LaunchCart.Forms

  setup %{conn: conn} do
    user = insert(:user)
    form = insert(:form, user: user)

    conn =
      conn
      |> log_in(user)
      |> visit("/forms/#{form.id}")
      |> wait_for_liveview()

    %{conn: conn, form: form}
  end

  test "adding an email", %{conn: conn, form: form} do
    conn
    |> assert_has("form-emails .empty", text: "Nobody is getting emails yet")
    |> click_button("Add an email address")
    |> fill_in("Send submissions to", with: "chris@foo.bar")
    |> fill_in("Subject line", with: "An email", exact: false)
    |> click_button("Save")
    |> assert_has("form-emails td", text: "chris@foo.bar")
    |> assert_has("form-emails td", text: "An email")

    assert [%{email: "chris@foo.bar", subject: "An email"}] = Forms.get_form!(form.id).form_emails
  end

  test "shows a validation error for an invalid address", %{conn: conn, form: form} do
    conn
    |> click_button("Add an email address")
    |> fill_in("Send submissions to", with: "not an email")
    |> click_button("Save")
    |> assert_has("form-emails [role=alert]", text: "doesn't look like a valid email")

    assert [] = Forms.get_form!(form.id).form_emails
  end

  test "editing and removing an email", %{form: form} = context do
    insert(:form_email, form: form, email: "old@foo.bar", subject: "Old subject")

    context.conn
    |> reload_page()
    |> wait_for_liveview()
    |> click("form-emails button", "Edit")
    |> fill_in("Send submissions to", with: "new@foo.bar")
    |> click_button("Save")
    |> assert_has("form-emails td", text: "new@foo.bar")
    |> refute_has("form-emails td", text: "old@foo.bar")
    |> click("form-emails button", "Remove")
    |> assert_has("form-emails .empty", text: "Nobody is getting emails yet")

    assert [] = Forms.get_form!(form.id).form_emails
  end
end
