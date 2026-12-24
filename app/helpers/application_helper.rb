module ApplicationHelper
  # Returns white or near-black depending on the luminance of a hex color,
  # used to keep text legible on colored accents (exposed as --user-fg).
  def contrast_color(hex)
    hex = hex.to_s.sub("#", "")
    return "#ffffff" if hex.length != 6

    r = hex[0, 2].to_i(16)
    g = hex[2, 2].to_i(16)
    b = hex[4, 2].to_i(16)
    luminance = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
    luminance > 0.55 ? "#111827" : "#ffffff"
  rescue StandardError
    "#ffffff"
  end

  # One or two letters for the avatar disc on a person card.
  def initials(name)
    parts = name.to_s.split(/[\s_-]+/).reject(&:empty?)
    return "?" if parts.empty?

    parts.first(2).map { |part| part[0] }.join.upcase
  end

  # What goes inside a .person-avatar disc: their photo, else initials.
  def avatar_content(user)
    user.avatar_saved? ? photo_tag(user) : initials(user.display_name)
  end

  # Someone's photo as an <img> (PhotosController).
  def photo_tag(user)
    image_tag(photo_path(user, user.avatar_version), alt: "", loading: "lazy", decoding: "async")
  end

  # The app's main pages, for the top nav (desktop) and the tab bar (phone):
  # [label, icon, path, current?]. Home is the brand on desktop.
  def nav_pages
    [
      [ "Everyone", :users, root_path, current_page?(root_path) || request.path.start_with?("/people") ],
      [ "My list", :gift, wishes_path, request.path.start_with?("/wishes") ],
      [ "Shopping", :shopping_bag, shopping_path, request.path.start_with?("/shopping") ]
    ]
  end

  # "example.com" from a link, for showing an old one without linking to it.
  def link_host_of(url)
    URI.parse(url.to_s).host&.delete_prefix("www.") || url
  rescue URI::InvalidURIError
    url
  end

  # The choices for who bought or gave something: `first` (chosen), each of
  # `people`, then a typed name. Every wish on a page has the same ones, so
  # they're made once for it.
  def people_options(first, people)
    (@people_options ||= {})[[ first, people.map(&:id) ]] ||=
      options_for_select([ first ] + people.map { |person| [ person.display_name, person.id ] } + [ [ "Someone else…", "name" ] ], first.last)
  end

  # Prices are whole cents: "$24.99", or "$25" when there are none.
  def money(cents)
    number_to_currency(cents / 100.0, precision: (cents % 100).zero? ? 0 : 2)
  end

  # "Sarah's", "James'".
  def possessive(name)
    name.end_with?("s") ? "#{name}'" : "#{name}'s"
  end

  # A person's disc: their photo, else initials, in their colour.
  # public: for a page anyone can open (a shared list): initials, not the
  # photo, and no wreath, since both need sign-in and their links name the
  # person's id.
  def person_avatar(user, class: nil, public: false)
    css = [ "person-avatar", binding.local_variable_get(:class) ].compact.join(" ")
    style = "--user-color: #{user.color}; --user-fg: #{contrast_color(user.color)}"
    # Christmas mode: their own wreath round it (Wreath, WreathsController).
    style += %(; --wreath: url("#{wreath_path(Wreath::VERSION, user.id, format: :svg)}")) if user.id && !public && AppSettings.christmas_mode?
    tag.span(public ? initials(user.display_name) : avatar_content(user), class: css, "aria-hidden": "true", style: style)
  end

  # "Birthday today!", "Birthday in 12 days", for the next month or so.
  def birthday_hint(user)
    days = user.days_to_birthday or return
    return if days > 45

    text = case days
    when 0 then "Birthday today!"
    when 1 then "Birthday tomorrow"
    else "Birthday in #{days} days"
    end
    tag.span(safe_join([ icon(:cake), text ]), class: "birthday-hint")
  end
end
