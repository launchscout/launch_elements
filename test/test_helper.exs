{:ok, _} = Application.ensure_all_started(:ex_machina)
{:ok, _} = PhoenixTest.Playwright.Supervisor.start_link()
Application.put_env(:phoenix_test, :base_url, LaunchCartWeb.Endpoint.url())

ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(LaunchCart.Repo, :manual)
