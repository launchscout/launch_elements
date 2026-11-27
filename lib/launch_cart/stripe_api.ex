defmodule LaunchCart.StripeApi do
  @moduledoc """
  Thin wrappers around stripity_stripe 3.x so the rest of the app can call
  Stripe with `(id, opts)` arguments, where `opts` carries options such as
  `connect_account:`.

  In stripity_stripe 3.x the second positional argument of most `retrieve`
  functions is request `params`, and request options moved to a third argument.
  Passing `[connect_account: ...]` in second position would silently query the
  platform account instead of the connected one, so call sites go through here.

  Each function is also the default for the matching `Application` env key that
  tests use to inject fakes (see `config/test.exs`).
  """

  def create_checkout_session(params, opts), do: Stripe.Checkout.Session.create(params, opts)

  def retrieve_checkout_session(session_id, opts),
    do: Stripe.Checkout.Session.retrieve(session_id, %{}, opts)

  def retrieve_price(price_id, opts), do: Stripe.Price.retrieve(price_id, %{}, opts)

  def list_products(params, opts), do: Stripe.Product.list(params, opts)

  def list_prices(params, opts), do: Stripe.Price.list(params, opts)

  @doc "Fetches a connected account by its id."
  def retrieve_account(account_id), do: Stripe.Account.retrieve(%{}, connect_account: account_id)
end
