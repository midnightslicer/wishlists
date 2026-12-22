# The site part of `link`, for showing: "amazon.com".
module LinkHost
  def link_host
    URI.parse(link).host&.delete_prefix("www.") if link
  rescue URI::InvalidURIError
    nil
  end
end
