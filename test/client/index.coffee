import assert from "@dashkite/assert"
import { test } from "@dashkite/amen"
import * as Fn from "@dashkite/joy/function"
import { sleep } from "@dashkite/joy/time"
import {
  Handle
  eventful
  field
  observable
  reactive
  recurrent
  renderable
  shadowed
  styleable
} from "../../src/index"

handleSuite = test "Handle", ->

  class PlainHandle extends Handle
    @tag "wl-plain"

  assert.equal PlainHandle.tag, "wl-plain"
  assert ( PlainHandle.Element? )

  el = document.createElement "wl-plain"
  document.body.appendChild el

  assert ( el instanceof PlainHandle.Element )
  assert ( el.handle instanceof PlainHandle )
  assert.equal el.handle.dom, el
  assert.equal el.handle.root, el

  el.handle.html = "<span>hi</span>"
  assert.equal el.innerHTML, "<span>hi</span>"
  assert.equal el.handle.html, "<span>hi</span>"

  boundTarget = null
  received = null
  el.handle.listen "ping", ( event ) ->
    boundTarget = @
    received = event.detail

  el.dispatchEvent new CustomEvent "ping", detail: "ok"
  assert.equal boundTarget, el.handle
  assert.equal received, "ok"

  dispatched = []
  document.body.addEventListener "wl-custom", ( event ) ->
    dispatched.push event
  el.handle.dispatch "wl-custom", value: 42

  assert.equal dispatched.length, 1
  assert.equal dispatched[ 0 ].bubbles, true
  assert.equal dispatched[ 0 ].cancelable, false
  assert.equal dispatched[ 0 ].composed, true
  assert.equal dispatched[ 0 ].detail.value, 42

  defaultEvents = []
  document.body.addEventListener "wl-default", ( event ) ->
    defaultEvents.push event.detail
  el.handle.dispatch "wl-default"
  assert.equal defaultEvents[ 0 ], el.handle

  el.remove()

shadowedSuite = test "shadowed", ->

  class extends shadowed()
    @tag "wl-shadowed"

  el = document.createElement "wl-shadowed"
  document.body.appendChild el
  await sleep 20

  assert ( el.shadowRoot? )
  assert.equal el.shadowRoot.mode, "open"
  assert.equal el.shadowRoot.delegatesFocus, true
  assert.equal el.handle.shadow, el.shadowRoot
  assert.equal el.handle.root, el.shadowRoot

  input = document.createElement "input"
  input.type = "text"
  el.shadowRoot.appendChild input
  el.focus()
  assert.equal el.shadowRoot.activeElement, input

  el.remove()

renderableSuite = test "renderable", ->

  base = Fn.pipe [ shadowed, renderable ]
  class extends base()
    @tag "wl-renderable"

  el = document.createElement "wl-renderable"
  document.body.appendChild el
  await sleep 20

  el.handle.render "<p class=\"msg\">First</p>"
  first = el.shadowRoot.querySelector "p.msg"
  assert.equal first.textContent, "First"

  el.handle.render "<p class=\"msg\">Second</p>"
  second = el.shadowRoot.querySelector "p.msg"
  assert.equal second.textContent, "Second"

  el.remove()

styleableSuite = test "styleable", ->

  cssColor = "p { color: rgb(255, 0, 0); }"
  cssWeight = "p { font-weight: 700; }"

  base = Fn.pipe [ shadowed, styleable ]
  class extends base()
    @tag "wl-styleable"
    @sheets [ cssColor, cssWeight ]

  el = document.createElement "wl-styleable"
  document.body.appendChild el
  await sleep 20

  el.handle.html = "<p>Styled</p>"
  p = el.shadowRoot.querySelector "p"
  styles = getComputedStyle p

  sheets = el.shadowRoot.adoptedStyleSheets
  assert ( sheets.length == 2 ), "adoptedStyleSheets length #{ sheets.length }"
  assert ( sheets[ 0 ] instanceof CSSStyleSheet )
  assert ( styles.color == "rgb(255, 0, 0)" ), "color #{ styles.color }"
  assert ( styles.fontWeight == "700" ), "weight #{ styles.fontWeight }"

  el.remove()

reactiveSuite = test "reactive", ->

  trace = []
  reactorOrder = []

  secondReactor = ( reactor ) ->
    reactorOrder.push "second"
    do ->
      for await event from reactor
        if event.name == "custom"
          trace.push "custom:#{ event.value }"
        yield event
      return

  firstReactor = ( reactor ) ->
    reactorOrder.push "first"
    do ->
      for await event from reactor
        yield event
      return

  class extends reactive()
    @tag "wl-reactive"
    @reactor secondReactor
    @reactors [ firstReactor ]
    @start -> trace.push "start"
    @connect -> trace.push "connect"
    @disconnect -> trace.push "disconnect"

  el = document.createElement "wl-reactive"
  await sleep 20
  assert ( "start" in trace )
  assert ( el.handle.channel? )
  assert.equal reactorOrder[ 0 ], "first"
  assert.equal reactorOrder[ 1 ], "second"

  document.body.appendChild el
  await sleep 20
  assert ( "connect" in trace )

  el.handle.channel.send { name: "custom", value: 99 }
  await sleep 20
  assert ( "custom:99" in trace )

  el.remove()
  await sleep 20
  assert ( "disconnect" in trace )

observableSuite = test "observable", ->

  events = []

  class extends observable()
    @tag "wl-observable"
    @observe.attributes [ "data-state" ]
    @reactor ( reactor ) ->
      for await event from reactor
        events.push event.name
        yield event
      return

  el = document.createElement "wl-observable"
  document.body.appendChild el
  await sleep 20

  el.setAttribute "data-state", "active"
  await sleep 30

  assert ( "modify" in events ), "events: #{ events.join "," }"
  el.remove()

recurrentSuite = test "recurrent", ->

  events = []

  class extends recurrent()
    @tag "wl-recurrent"
    @reactor ( reactor ) ->
      for await event from reactor
        events.push event.name
        yield event
      return

  el = document.createElement "wl-recurrent"
  el.style.display = "block"
  el.style.width = "100px"
  el.style.height = "100px"
  document.body.appendChild el

  attempts = 0
  while !( "show" in events ) && ( attempts < 20 )
    await sleep 25
    attempts += 1

  assert ( "show" in events ), "events: #{ events.join "," }"
  el.remove()

eventfulSuite = test "eventful", ->

  captured = []

  base = Fn.pipe [ shadowed, eventful ]
  class extends base()
    @tag "wl-eventful"
    @click().prevent().send "clicked"
    @reactor ( reactor ) ->
      for await event from reactor
        if event.name == "clicked"
          captured.push event
        yield event
      return

  el = document.createElement "wl-eventful"
  document.body.appendChild el
  await sleep 20

  button = document.createElement "button"
  button.textContent = "Go"
  el.shadowRoot.appendChild button

  clickEvent = new MouseEvent "click",
    bubbles: true
    cancelable: true
    composed: true

  notCanceled = button.dispatchEvent clickEvent
  await sleep 20

  assert.equal notCanceled, false
  assert.equal captured.length, 1
  assert.equal captured[ 0 ].name, "clicked"
  assert.equal captured[ 0 ].domevent, clickEvent
  assert.equal captured[ 0 ].snapshot.target, button
  assert ( Array.isArray captured[ 0 ].snapshot.path )
  assert ( button in captured[ 0 ].snapshot.path )
  assert ( el in captured[ 0 ].snapshot.path )

  el.remove()

fieldSuite = test "field", ->

  class FieldHandle extends field()
    @tag "wl-field"

  assert.equal FieldHandle.Element.formAssociated, true

  form = document.createElement "form"
  el = document.createElement "wl-field"
  el.setAttribute "name", "username"
  form.appendChild el
  document.body.appendChild form
  await sleep 20

  assert ( el.shadowRoot? )
  assert.equal el.shadowRoot.delegatesFocus, true
  assert.equal el.form, form
  assert.equal el.name, "username"
  assert.equal el.type, "wl-field"
  assert.equal el.willValidate, true

  el.value = "alice"
  assert.equal el.value, "alice"
  data = new FormData form
  assert.equal ( data.get "username" ), "alice"

  el.setValidity { valueMissing: true }, "Required"
  assert.equal el.checkValidity(), false
  assert.equal el.validity.valueMissing, true
  assert.equal el.validationMessage, "Required"
  assert.equal el.reportValidity(), false

  el.setValidity {}
  assert.equal el.checkValidity(), true
  assert.equal el.validity.valid, true
  assert.equal el.reportValidity(), true

  form.remove()

do ->
  try
    window.__test = await test "Wayland", [
      handleSuite
      shadowedSuite
      renderableSuite
      styleableSuite
      reactiveSuite
      observableSuite
      recurrentSuite
      eventfulSuite
      fieldSuite
    ]
  catch error
    window.__testError =
      message: error?.message ? String error
      stack: error?.stack
