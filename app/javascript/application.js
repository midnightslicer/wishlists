// Entry point for the build script in your package.json
//
// Turbo itself, plus the one thing the app needs from turbo-rails: Rails's
// _method in form posts (PATCH, DELETE). turbo-rails' own entry also brings
// Action Cable, which nothing here connects to. (By path: the package only
// exports the whole of itself.)
import * as Turbo from "@hotwired/turbo"
import { encodeMethodIntoRequestBody } from "../../node_modules/@hotwired/turbo-rails/app/javascript/turbo/fetch_requests"
import "./controllers"

window.Turbo = Turbo
addEventListener("turbo:before-fetch-request", encodeMethodIntoRequestBody)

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
    event.detail.render = (currentBody, newBody) => {
      Turbo.morphBodyElements(currentBody, newBody)
      keepPermanentElementsSingle(currentBody)
    }
  }
  previewShown = isPreview
})

// Turbo still wraps a custom render in its keep-permanent-elements step: it
// swaps each data-turbo-permanent element (the snow) in the new page for a
// placeholder, and afterwards leaves a copy where the original was and moves
// the original into the placeholder. A replace throws the old page away, copy
// and all; a morph keeps the old page, so the copy would stay, and every such
// visit would add another snowfall. Take the original out of its old spot
// (the morph leaves it there) so there's nothing to copy; Turbo then puts it
// back in at its placeholder.
function keepPermanentElementsSingle(body) {
  for (const placeholder of body.querySelectorAll("meta[name=turbo-permanent-placeholder][content]")) {
    document.getElementById(placeholder.content)?.remove()
  }
}

// Signed out (the sign-in page after "Sign out", say): forget every page
// Turbo kept. Otherwise Back would paint the last person's lists and shopping
// from memory without asking the server, spoiling surprises on a shared
// tablet. With the cache empty, Back asks the server, which says sign in.
document.addEventListener("turbo:load", () => {
  if (!document.body.hasAttribute("data-signed-in")) Turbo.cache.clear()
})
