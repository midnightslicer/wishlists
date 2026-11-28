import { Controller } from "@hotwired/stimulus"

// Snow drifting down over the page: 20 snowflakes at a time, and no two
// alike, ever.
//
// Every flake is drawn from a seed: one arm (a spine, a few pairs of side
// branches, maybe a tip) turned six ways, round a centre that is a hexagon,
// a ring, a star of short spokes or nothing. Each time a flake falls off the
// bottom it comes back at the top as a new one, from the next seed, in a new
// spot. Bigger flakes fall faster and show brighter, so the small ones read
// as further away.
//
// Where a flake lands, it adds to a drift along the bottom of the screen
// (Pile), so the longer the page is open the deeper the snow gets, with no
// limit: leave it long enough (hours) and it buries the page. The layer is data-turbo-permanent, so the snow and its drift carry
// on across visits and morphs; a reload starts with clear ground.
// Decoration only: aria-hidden, clicks pass through, and it's hidden for
// prefers-reduced-motion (in the stylesheet).
const COUNT = 20
const SVG = "http://www.w3.org/2000/svg"

export default class extends Controller {
  connect() {
    // Kept from the last page, drift and all. (The state lives on the
    // element: that's what Turbo carries over, not necessarily this controller.)
    this.fitUnderNav()
    if (!this.element.snowPile) this.start()
    this.pile = this.element.snowPile
    window.addEventListener("resize", this.resize)
  }

  disconnect() {
    window.removeEventListener("resize", this.resize)
  }

  start() {
    this.seed = Math.floor(Math.random() * 1e9) // a different snowfall each visit
    for (let i = 0; i < COUNT; i++) this.element.append(this.slot())
    const pile = new Pile(this.element)
    this.element.append(pile.svg) // after the flakes, so they sink into it
    this.element.snowPile = pile
    this.element.addEventListener("animationiteration", this.refall)
  }

  resize = () => {
    this.fitUnderNav()
    this.pile.resize()
  }

  // Snow starts below the top bar, not behind it (see .snow in the stylesheet).
  fitUnderNav() {
    const nav = document.querySelector(".nav")
    this.element.style.setProperty("--snow-top", `${nav ? nav.offsetHeight : 0}px`)
  }

  // One falling place in the snow. Its size and speed stay; the flake in it
  // changes every time round.
  slot() {
    const random = mulberry32(this.seed++)
    const between = (low, high) => low + random() * (high - low)
    const size = between(12, 30) // px
    const near = (size - 12) / 18 // 0 far away … 1 close up
    const fall = between(32, 42) - near * 17 // seconds top to bottom

    const holder = document.createElement("span")
    holder.className = "snowflake"
    setVars(holder, {
      "--size": `${size.toFixed(1)}px`,
      "--fall": `${fall.toFixed(1)}s`,
      "--delay": `${(-random() * fall).toFixed(1)}s`, // already mid-fall on load
      "--opacity": (0.45 + near * 0.5).toFixed(2)
    })
    this.redraw(holder)
    return holder
  }

  // Landed: it joins the drift, and comes back at the top as a new flake,
  // somewhere else.
  refall = (event) => {
    if (event.animationName !== "snow-fall") return
    const holder = event.target
    this.pile.land(holder.offsetLeft + holder.offsetWidth / 2, holder.offsetWidth)
    this.redraw(holder)
  }

  redraw(holder) {
    const random = mulberry32(this.seed++)
    const between = (low, high) => low + random() * (high - low)
    const flake = drawFlake(random, between)
    setVars(holder, { "--x": `${between(0, 100).toFixed(1)}%` })
    setVars(flake, {
      "--sway": `${between(12, 48).toFixed(0)}px`,
      "--sway-time": `${between(3, 7).toFixed(1)}s`,
      "--spin": `${between(20, 90).toFixed(0)}deg`
    })
    holder.replaceChildren(flake)
  }
}

// The drift: a height for every few pixels across the screen, drawn as one
// soft-edged shape. A landing flake heaps a little mound where it lands, and
// each landing lets the snow settle a touch, so it builds into rolling
// drifts rather than spikes. It only stops at the top of the screen.
const COLUMN = 6 // px
class Pile {
  constructor(layer) {
    this.layer = layer
    this.svg = document.createElementNS(SVG, "svg")
    this.svg.classList.add("snow-pile")
    this.svg.setAttribute("preserveAspectRatio", "none")
    this.path = document.createElementNS(SVG, "path")
    this.svg.append(this.path)
    this.heights = new Float32Array(0)
    this.resize()
  }

  // Keep the drift's shape across a new width (turning a phone, say).
  resize() {
    const old = this.heights
    this.width = this.layer.clientWidth || window.innerWidth
    this.limit = this.layer.clientHeight || window.innerHeight // buried: there's nowhere higher to draw
    this.heights = new Float32Array(Math.ceil(this.width / COLUMN) + 1)
    if (old.length) {
      this.heights.forEach((_, i) => {
        this.heights[i] = Math.min(this.limit, old[Math.round(i / (this.heights.length - 1) * (old.length - 1))])
      })
    }
    this.draw()
  }

  land(x, size) {
    // A phone gets the same snowfall over less ground: smaller mounds, so
    // it fills up at about the same pace as a wide screen.
    const peak = size * 0.07 * Math.min(1, Math.max(0.35, this.width / 1200))
    const spread = size * 1.3
    const centre = x / COLUMN
    const reach = Math.ceil(spread * 3 / COLUMN)
    const h = this.heights
    for (let i = Math.max(0, Math.floor(centre - reach)); i <= Math.min(h.length - 1, centre + reach); i++) {
      const distance = (i - centre) * COLUMN
      h[i] = Math.min(this.limit, h[i] + peak * Math.exp(-(distance * distance) / (2 * spread * spread)))
    }
    const last = h.length - 1
    for (let i = 0; i <= last; i++) h[i] = h[Math.max(0, i - 1)] * 0.1 + h[i] * 0.8 + h[Math.min(last, i + 1)] * 0.1 // settle
    if (!this.frame) this.frame = requestAnimationFrame(() => { this.frame = null; this.draw() })
  }

  draw() {
    const h = this.heights
    const top = Math.ceil(Math.max(0, ...h)) + 4 // only as tall as the snow
    this.svg.setAttribute("viewBox", `0 0 ${this.width} ${top}`)
    this.svg.setAttribute("height", top)
    const y = (i) => (top - h[i]).toFixed(1)
    let d = `M0 ${top}L0 ${y(0)}`
    for (let i = 1; i < h.length; i++) { // smooth: curve through the midpoints
      const mid = ((i - 0.5) * COLUMN).toFixed(1)
      d += `Q${((i - 1) * COLUMN)} ${y(i - 1)} ${mid} ${((top - (h[i - 1] + h[i]) / 2)).toFixed(1)}`
    }
    d += `L${this.width} ${top}Z`
    this.path.setAttribute("d", d)
  }
}

function setVars(element, vars) {
  for (const [name, value] of Object.entries(vars)) element.style.setProperty(name, value)
}

// One snowflake as an SVG, centred on 0,0 in a 100×100 box.
function drawFlake(random, between) {
  const svg = document.createElementNS(SVG, "svg")
  svg.setAttribute("viewBox", "-50 -50 100 100")
  const group = document.createElementNS(SVG, "g")
  group.setAttribute("fill", "none")
  group.setAttribute("stroke", "currentColor")
  group.setAttribute("stroke-linecap", "round")
  group.setAttribute("stroke-linejoin", "round")
  group.setAttribute("stroke-width", between(2.5, 4.5).toFixed(1))
  svg.append(group)

  // One arm, pointing up.
  const length = between(36, 46)
  let arm = `M0 0V${-length.toFixed(1)}`
  const pairs = 1 + Math.floor(random() * 3)
  for (let i = 0; i < pairs; i++) {
    const at = between(0.3 + i * 0.18, 0.42 + i * 0.18) * length
    const reach = between(6, 18) * (1 - at / length / 1.4)
    const angle = between(35, 65) * Math.PI / 180
    const dx = (reach * Math.sin(angle)).toFixed(1)
    const dy = (reach * Math.cos(angle)).toFixed(1)
    arm += `M${-dx} ${(-at - dy).toFixed(1)}L0 ${(-at).toFixed(1)}L${dx} ${(-at - dy).toFixed(1)}`
  }
  const tip = random()
  if (tip < 0.3) { // a little diamond on the end
    const d = between(3, 5)
    arm += `M0 ${(-length).toFixed(1)}l${d.toFixed(1)} ${(-d).toFixed(1)}l${(-d).toFixed(1)} ${(-d).toFixed(1)}l${(-d).toFixed(1)} ${d.toFixed(1)}z`
  } else if (tip < 0.55) { // a forked end
    const d = between(4, 7)
    arm += `M${-d.toFixed(1)} ${(-length - d).toFixed(1)}L0 ${(-length).toFixed(1)}L${d.toFixed(1)} ${(-length - d).toFixed(1)}`
  }
  for (let turn = 0; turn < 6; turn++) {
    const path = document.createElementNS(SVG, "path")
    path.setAttribute("d", arm)
    path.setAttribute("transform", `rotate(${turn * 60})`)
    group.append(path)
  }

  // The centre.
  const centre = random()
  const r = between(5, 11)
  if (centre < 0.35) {
    const hexagon = document.createElementNS(SVG, "polygon")
    const offset = random() < 0.5 ? 0 : 30
    hexagon.setAttribute("points", [0, 1, 2, 3, 4, 5].map((k) => {
      const a = (k * 60 + offset) * Math.PI / 180
      return `${(r * Math.sin(a)).toFixed(1)},${(-r * Math.cos(a)).toFixed(1)}`
    }).join(" "))
    group.append(hexagon)
  } else if (centre < 0.6) {
    const ring = document.createElementNS(SVG, "circle")
    ring.setAttribute("r", (r * 0.7).toFixed(1))
    group.append(ring)
  } else if (centre < 0.8) { // short spokes between the arms
    const spokes = document.createElementNS(SVG, "path")
    spokes.setAttribute("d", [0, 1, 2, 3, 4, 5].map((k) => {
      const a = (k * 60 + 30) * Math.PI / 180
      return `M0 0L${(r * 1.3 * Math.sin(a)).toFixed(1)} ${(-r * 1.3 * Math.cos(a)).toFixed(1)}`
    }).join(""))
    group.append(spokes)
  }
  return svg
}

// A small seeded random number generator, so each seed is the same flake every time.
function mulberry32(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}
