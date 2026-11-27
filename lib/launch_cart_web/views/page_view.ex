defmodule LaunchCartWeb.PageView do
  use LaunchCartWeb, :view

  # How many items each dashboard panel lists before linking to "See all".
  @dashboard_limit 5

  def dashboard_items(items), do: Enum.take(items, @dashboard_limit)

  def more_count(items), do: max(length(items) - @dashboard_limit, 0)

  def count_label(1, singular, _plural), do: "1 #{singular}"
  def count_label(count, _singular, plural), do: "#{count} #{plural}"
end
