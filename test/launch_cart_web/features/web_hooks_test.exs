defmodule LaunchCartWeb.Features.WebHooksTest do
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

  test "adding a web hook", %{conn: conn, form: form} do
    conn
    |> click_button("Add a webhook")
    |> fill_in("Name", with: "My new webhook")
    |> fill_in("URL", with: "http://www.cnn.com")
    |> click_button("Save")
    |> assert_has("web-hooks li", text: "My new webhook")

    assert [%{description: "My new webhook", url: "http://www.cnn.com"}] =
             Forms.get_form!(form.id).web_hooks
  end

  test "requires a full URL", %{conn: conn, form: form} do
    conn
    |> click_button("Add a webhook")
    |> fill_in("Name", with: "Broken")
    |> fill_in("URL", with: "cnn.com")
    |> click_button("Save")
    |> assert_has("web-hooks [role=alert]", text: "starting with https://")

    assert [] = Forms.get_form!(form.id).web_hooks
  end

  test "removing a web hook", %{form: form} = context do
    insert(:web_hook, form: form, description: "Zapier")

    context.conn
    |> reload_page()
    |> wait_for_liveview()
    |> assert_has("web-hooks li", text: "Zapier")
    |> click("web-hooks button", "Remove")
    |> assert_has("web-hooks .empty", text: "No webhooks yet")

    assert [] = Forms.get_form!(form.id).web_hooks
  end
end
