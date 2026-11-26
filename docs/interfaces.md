# Wayland Interfaces

This document defines the architectural boundaries, public exports, and environment contracts for `@dashkite/wayland`. For complete method details and examples, read [Reference](reference.md). For usage patterns, testing, and architectural notes, read [Recipes](recipes.md), [Testing](testing.md), and [Technical Notes](technical-notes.md).

## Public Interface

The public interface comprises all symbols re-exported from the root package `@dashkite/wayland` (`src/index.coffee` -> `build/browser/src/index.js`, configured via `"exports": { ".": { "browser": "./build/browser/src/index.js" } }`). `@dashkite/wayland` exports **9 modules**: the base controller class `Handle` and **8 composable mixins** (`eventful`, `field`, `observable`, `reactive`, `recurrent`, `renderable`, `shadowed`, `styleable`).

Callers at this boundary execute in a Web Components browser environment providing `HTMLElement`, `customElements`, `CustomEvent`, `MutationObserver`, `IntersectionObserver`, `CSSStyleSheet` / `adoptedStyleSheets`, and `ElementInternals` (for `field`). Mixin functions default their `base` argument to `Handle` and compose idempotently via `Fn.pipe`.

### Base Controller (`./handle`)

- [`Handle`](reference.md#handle): Controller class decoupling custom element DOM lifecycle from component logic.
  - $constructor :: dom \to Handle$ (`@dom = dom`)
  - $root :: () \to ShadowRoot \mid HTMLElement$ (getter returning `@shadow ? @dom`)
  - $html :: () \to string$ / $html= :: string \to string$ (getter/setter delegating to `@root.innerHTML`)
  - $\varphi tag :: string \to \varnothing$ (defines `HTMLElement` subclass calling `@handle.connect()` / `@handle.disconnect()`, registers `customElements.define`, sets `@Element` and `@tag = name`)
  - $listen :: (string, EventListener) \to \varnothing$ (attaches `@`-bound listener on `@root`)
  - $dispatch :: (string, unknown?) \to boolean$ (dispatches bubbling, non-cancelable, `composed: true` `CustomEvent` on `@dom`, defaulting `detail` to `@`)

### Shadow DOM & Rendering Mixins

- [`shadowed`](reference.md#shadowed) (`./shadowed`): $shadowed :: (Class?) \to Class$ (defaults `base = Handle`; automatically composes `reactive`).
  - Getter $shadow :: () \to ShadowRoot \mid null$ (`@dom.shadowRoot`).
  - On `@start`, if `!@dom.shadowRoot?`, attaches an open shadow root with **`delegatesFocus: true`** (`{ mode: "open", delegatesFocus: true }`).
- [`renderable`](reference.md#renderable) (`./renderable`): $renderable :: (Class?) \to Class$ (defaults `base = Handle`; standalone—does not compose `reactive`).
  - $render :: content \to \varnothing$ (delegates to `@dashkite/zest` `($ @root).render content`).
- [`styleable`](reference.md#styleable) (`./styleable`): $styleable :: (Class?) \to Class$ (defaults `base = Handle`; automatically composes `reactive`).
  - $\varphi sheets :: [string \mid CSSStyleSheet] \dashrightarrow \varnothing$ (registers `@start` hook invoking `Stylist.sheets(@root, list)`, converting CSS strings to `CSSStyleSheet` instances synchronously on `@root.adoptedStyleSheets` and resolving `https://` URLs asynchronously; note that `@dashkite/stylist@0.7.31` checks `value?.startsWith` in `isURL`, so string stylesheets are supported directly).

### Reactivity & Lifecycle Mixin

- [`reactive`](reference.md#reactive) (`./reactive`): $reactive :: (Class?) \to Class$ (defaults `base = Handle`).
  - $run :: () \to \varnothing$ (creates `@channel = Channel.make()`, pipes `@constructor._reactors` with `@channel`, executes synchronous, Promise-returning, or async-generator reactors, and runs matching `@constructor._handlers[event.name]` callbacks; async-generator reactors must `yield event` so downstream reactors and lifecycle handlers receive events).
  - $\varphi reactor :: ReactorFn \to \varnothing$ (appends reactor function to `@_reactors`).
  - $\varphi reactors :: [ReactorFn] \to \varnothing$ (prepends reactor functions ahead of `@_reactors`).
  - $\varphi start :: (() \to \varnothing) \to \varnothing$, $\varphi connect :: (() \to \varnothing) \to \varnothing$, $\varphi disconnect :: (() \to \varnothing) \to \varnothing$.
  - Overrides $\varphi tag :: string \to \varnothing$ so element instantiation executes `@handle.run()` and sends `{ name: "start" }`, `connectedCallback` sends `{ name: "connect" }`, and `disconnectedCallback` sends `{ name: "disconnect" }` on `@handle.channel`.

### DOM Observer & Event Mixins

- [`observable`](reference.md#observable) (`./observable`): $observable :: (Class?) \to Class$ (defaults `base = Handle`; automatically composes `reactive`).
  - $\varphi observe.attributes :: [string] \to \varnothing$, $\varphi observe.children :: () \to \varnothing$, $\varphi observe.descendents :: () \to \varnothing$ (attach `MutationObserver` hooks on `@start` via Zest `.modify`, sending `{ name: "modify" }` to `@channel`).
  - $\varphi modify :: (() \to \varnothing) \to \varnothing$ (registers static modify callback).
- [`recurrent`](reference.md#recurrent) (`./recurrent`): $recurrent :: (Class?) \to Class$ (defaults `base = Handle`; automatically composes `reactive`).
  - Automatically attaches `IntersectionObserver` hooks on `@start` via Zest `.show` / `.hide`, sending `{ name: "show" }` and `{ name: "hide" }` events to `@channel`.
  - $\varphi show :: (() \to \varnothing) \to \varnothing$, $\varphi hide :: (() \to \varnothing) \to \varnothing$ (registers static show/hide callbacks).
- [`eventful`](reference.md#eventful) (`./eventful`): $eventful :: (Class?) \to Class$ (defaults `base = Handle`; automatically composes `reactive`).
  - $\varphi listen :: string \to ListenerProxy$ (attaches `($ @root).listen(event)` on `@start`, returning a chainable `Proxy` supporting `.send(alias?)`, `.apply(handler)`, and Zest `Listener` modifiers `capture`, `stop`, `prevent`, `intercept`, `matches`, `within`, `filter`; `.send` emits `{ name: alias ? event.name, domevent, snapshot: { name, target, path } }` to `@channel`).
  - $\varphi capture :: string \to ListenerProxy$ (shorthand for `@listen(event).capture()`).
  - Convenience methods: `bind`, `blur`, `change`, `click`, `doubleclick`, `focus`, `focusin`, `focusout`, `keyup`, `keydown`, `input`, `invalid` (via `@capture`), `load`, `mouseup`, `mousedown`, `mouseenter`, `mouseover`, `mouseout`, `mousemove`, `resize`, `scroll`, `select`, `submit`, `unload`.

### Form-Associated Element Mixin

- [`field`](reference.md#field) (`./field`): $field :: (Class?) \to Class$ (defaults `base = Handle`; automatically composes `reactive`).
  - Overrides $\varphi tag :: string \to \varnothing$ to define a form-associated `HTMLElement` subclass (`@formAssociated = true`) that creates `@handle`, attaches an open shadow root with **`delegatesFocus: true`**, calls `@attachInternals()`, runs `@handle.run()`, and emits `"start"`, `"connect"`, and `"disconnect"` on `@handle.channel`.
  - Exposes `value` (getter/setter synchronized with `@internals.setFormValue`), `form`, `name`, `type`, `validity`, `validationMessage`, `willValidate`, `setValidity`, `checkValidity`, and `reportValidity` on the custom **`Element`** instance (`@dom` from within `Handle`).

## Internal Interfaces

Internal helpers are not exported from `@dashkite/wayland`'s root entrypoint and operate on internal contract trust:

- `src/metaclass.coffee`: $metaclass :: Class? \to Class$ (defaults `base = Object`), providing `@classGetters`, `@classProperties`, `@getters`, and `@properties` via `@dashkite/joy/metaclass`.
- `src/helpers/once.coffee` (mapped via `#helpers/once`): $once :: (symbol, MixinFn) \to MixinFn$, guarding mixin application with a unique `Symbol import.meta.url` marker so repeated mixins in a composition pipeline are applied at most once.

## Boundary Evolution

When changing `@dashkite/wayland`'s public exports, mixin signatures, or custom-element contracts, update the Contract Triad in lockstep:

1. **Code**: `src/index.coffee` and `src/*.coffee` (compiled via `genie.yaml` browser target).
2. **Tests**: Zero-mock `@dashkite/amen` assertions in [`test/index.coffee`](../test/index.coffee) and [`test/client/index.coffee`](../test/client/index.coffee) verifying all exports from `build/browser/src/index.js` in headless Chromium.
3. **Documentation**: [`docs/interfaces.md`](interfaces.md), [`docs/reference.md`](reference.md), and [`README.md`](../README.md).
