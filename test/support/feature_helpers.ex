defmodule LaunchCartWeb.FeatureHelpers do
  @moduledoc """
  Shared steps for Playwright feature tests.
  """
  import PhoenixTest

  @doc "Logs in through the real login form. Factory users have the password \"password\"."
  def log_in(conn, user) do
    conn
    |> visit("/users/log_in")
    |> fill_in("Email", with: user.email)
    |> fill_in("Password", with: "password")
    |> click_button("Log in")
    |> assert_has("a", text: "Log out")
  end

  @doc "Waits until the LiveView on the page has connected."
  def wait_for_liveview(conn), do: assert_has(conn, ".phx-connected")
end
