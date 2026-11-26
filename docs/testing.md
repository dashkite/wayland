# Testing

This document outlines the testing strategy for the Wayland library.

Wayland utilizes the `amen` testing framework combined with `@dashkite/assert` for its test assertions. The testing architecture focuses on verifying that mixins apply correctly to the base Handle and that reactive components respond predictably to simulated events.

To execute the test suite, developers run the Genie task runner:

```bash
npx genie test
```

If the Genie task runner is unavailable in the environment, the tests can be triggered via `node` directly on the test entry point.

## Running Tests and Linting

In this Genie-managed package, run tests via PNPM (which automatically compiles sources and executes the build prerequisite—do not run `pnpm build` beforehand):

```bash
pnpm test
```

Run CoffeeLint and Dust Bunny deterministic checks via:

```bash
npx genie lint
```

### Zero-Mock Headless Chromium Suite

Because `@dashkite/wayland`, `@dashkite/zest`, and `@dashkite/stylist` target browser APIs and `"browser"` package exports, [`test/index.coffee`](../test/index.coffee) bundles [`test/client/index.coffee`](../test/client/index.coffee) in memory with `esbuild` (`platform: "browser"`) directly against `build/browser/src/index.js`, serves it over `express`, and executes real zero-mock `@dashkite/amen` suites in headless Chromium via `@dashkite/mimic` and `@dashkite/katana` covering all 9 exports:

- `Handle`: `@tag`, `root`, `html`, `listen`, and `dispatch` (`CustomEvent` + `customElements.define`)
- `shadowed`: open `shadowRoot` with `delegatesFocus: true` and native focus delegation
- `renderable`: `render` patching real Shadow DOM nodes via `@dashkite/zest` / `flashdom`
- `styleable`: `@sheets` populating `adoptedStyleSheets` and computed styles via `@dashkite/stylist`
- `reactive`: `@reactor`, `@reactors` prepend ordering, `@start`, `@connect`, `@disconnect`, and `@channel`
- `observable`: `@observe.attributes` delivering real `MutationObserver` `"modify"` events
- `recurrent`: real `IntersectionObserver` `"show"` events delivered into `@reactor`
- `eventful`: `@click().prevent().send(...)` delivering real DOM events and `composedPath()` snapshots
- `field`: `@formAssociated == true`, `delegatesFocus: true`, `ElementInternals` `value` / `FormData`, `form`, `setValidity`, `checkValidity`, and `reportValidity` inside a real `<form>`
