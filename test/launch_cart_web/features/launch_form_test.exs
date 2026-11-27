defmodule LaunchCartWeb.Features.LaunchFormTest do
  use PhoenixTest.Playwright.Case, async: false

  import LaunchCart.Factory

  alias LaunchCart.Repo
  alias LaunchCart.Forms

  setup do
    bypass = Bypass.open()
    form = insert(:form)
    insert(:web_hook, form: form, url: "http://localhost:#{bypass.port}/hook")

    Bypass.expect_once(bypass, "POST", "/hook", fn conn ->
      Plug.Conn.resp(conn, 200, "")
    end)

    {:ok, %{form: form}}
  end

  test "submit form", %{conn: conn, form: form} do
    conn
    |> visit("/fake_form/#{form.id}")
    |> fill_in("First Name", with: "Bob")
    |> fill_in("Last Name", with: "Jones")
    |> refute_has("[slot=success]")
    |> click_button("Send it!")
    |> assert_has("[slot=success]", text: "It totally worked")
    |> refute_has("launch-form form")

    assert %{responses: [%{response: %{"first_name" => "Bob", "last_name" => "Jones"}}]} =
             Forms.get_form!(form.id) |> Repo.preload(:responses)
  end
end
