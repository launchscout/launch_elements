defmodule LaunchCart.Comments.CommentEmail do
  import Swoosh.Email

  alias LaunchCart.Comments.Comment
  alias LaunchCart.CommentSites.CommentSite
  alias LaunchCartWeb.Router.Helpers, as: Routes

  @doc "Tells a comment site's owner about a new comment."
  def comment_added(
        %Comment{url: url, comment: comment, author: author, approved: approved},
        %CommentSite{name: site_name} = site,
        owner_email
      ) do
    status =
      if approved,
        do: "It's already published.",
        else: "It's waiting for your approval before it appears on your site."

    new()
    |> to(owner_email)
    |> from({"Launch Comments", "launchform@launchscout.com"})
    |> subject(if approved, do: "New comment on #{site_name}", else: "Comment to review on #{site_name}")
    |> text_body("""
    #{author} left a comment on #{url}

    #{comment}

    #{status}
    Review comments: #{Routes.comment_site_comments_url(LaunchCartWeb.Endpoint, :index, site)}
    """)
  end
end
