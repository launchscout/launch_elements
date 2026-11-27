defmodule LaunchCartWeb.Features.LaunchCartTest do
  use PhoenixTest.Playwright.Case, async: false

  import LaunchCart.Factory

  alias LaunchCart.Test.FakeLaunch
  alias LaunchCart.Repo
  alias LaunchCart.Carts.Cart

  setup do
    products = FakeLaunch.populate_cache()
    store = insert(:store)
    {:ok, %{products: products, store: store}}
  end

  defp add_onesie(conn, store) do
    conn
    |> visit("/fake_stores/#{store.id}")
    |> assert_has("h1", text: "My Store")
    |> click("button#add-price_123")
    |> assert_has("[part=cart-count]", text: "1")
  end

  test "add item", %{conn: conn, store: store} do
    conn
    |> add_onesie(store)
    |> click_button("View Cart")
    |> assert_has("#cart-details")
    |> assert_has("[part=cart-summary-item]", text: "Nifty onesie")

    assert Repo.get_by(Cart, store_id: store.id)
  end

  test "alter quantity", %{conn: conn, store: store} do
    conn
    |> add_onesie(store)
    |> click_button("View Cart")
    |> assert_has("[part=cart-summary-item]", text: "Nifty onesie")
    |> assert_has("td[part=cart-summary-qty]", text: "1")
    |> click("button[part=cart-increase-qty-button]")
    |> assert_has("td[part=cart-summary-qty]", text: "2")
    |> click("button[part=cart-decrease-qty-button]")
    |> assert_has("td[part=cart-summary-qty]", text: "1")
  end

  test "add item and reload", %{conn: conn, store: store} do
    conn
    |> add_onesie(store)
    |> visit("/fake_stores/#{store.id}")
    |> assert_has("[part=cart-count]", text: "1")
  end

  test "after checkout", %{conn: conn, store: store} do
    cart = insert(:cart, store: store, status: :checkout_complete)

    conn
    |> visit("/fake_stores/#{store.id}")
    |> evaluate("window.localStorage.setItem('cart_id', '#{cart.id}')")
    |> visit("/fake_stores/#{store.id}")
    |> assert_has("[slot=checkout-complete]", text: "OMG Thanks")
  end

  test "remove item from cart", %{conn: conn, store: store} do
    conn
    |> add_onesie(store)
    |> click_button("View Cart")
    |> assert_has("[part=cart-summary-item]", text: "Nifty onesie")
    |> click_button("Remove item")
    |> refute_has("[part=cart-summary-item]", text: "Nifty onesie")

    cart = Repo.get_by(Cart, store_id: store.id) |> Repo.preload(:items)
    assert Enum.count(cart.items) == 0
  end
end
