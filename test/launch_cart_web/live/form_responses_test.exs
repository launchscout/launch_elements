defmodule LaunchCartWeb.FormResponsesTest do
  use LaunchCartWeb.ConnCase

  import Phoenix.LiveViewTest
  import LaunchCart.Factory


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

    test "lists all form reponses for form", %{conn: conn, form: form} do
      insert(:form_response, form: form, response: %{foo: "bar"})
      insert(:form_response, form: form, response: %{foo: "wuzzle", bing: "baz"})
      {:ok, _index_live, html} = live(conn, Routes.form_form_responses_path(conn, :index, form))

      assert html =~ "2 responses"
      assert html =~ "<th>Foo</th>"
      assert html =~ "<th>Bing</th>"
      assert html =~ "bar"
      assert html =~ "wuzzle"
      assert html =~ "baz"
    end

    test "shows an empty state when there are no responses", %{conn: conn, form: form} do
      {:ok, _index_live, html} = live(conn, Routes.form_form_responses_path(conn, :index, form))

      assert html =~ "No responses yet"
    end
  end
end
