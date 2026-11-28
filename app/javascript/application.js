// Entry point for the build script in your package.json
import { Turbo } from "@hotwired/turbo-rails"
import "./controllers"

// On a visit to a page seen before, Turbo paints its cached copy at once
// (the preview: phones never prefetch, so this is what makes a tap feel
// instant) and then the fresh page. Replacing the preview would play every
// entrance animation a second time, a jitter; morphing the fresh page into
// it keeps the elements, so they animate once and only what changed updates.
let previewShown = false
document.addEventListener("turbo:visit", () => { previewShown = false })
document.addEventListener("turbo:before-render", (event) => {
  const isPreview = document.documentElement.hasAttribute("data-turbo-preview")
  if (!isPreview && previewShown && event.detail.renderMethod === "replace") {
    event.detail.render = (currentBody, newBody) => Turbo.morphBodyElements(currentBody, newBody)
  }
  previewShown = isPreview
})

// Signed out (the sign-in page after "Sign out", say): forget every page
// Turbo kept. Otherwise Back would paint the last person's lists and shopping
// from memory without asking the server, spoiling surprises on a shared
// tablet. With the cache empty, Back asks the server, which says sign in.
document.addEventListener("turbo:load", () => {
  if (!document.body.hasAttribute("data-signed-in")) Turbo.cache.clear()
})
