import express from "express"
import esbuild from "esbuild"
import { test } from "@dashkite/amen"
import print from "@dashkite/amen-console"
import { pipe } from "@dashkite/joy/function"
import * as K from "@dashkite/katana"
import Mimic from "@dashkite/mimic"

allPassed = ( node ) ->
  if !node?
    false
  else
    result = node[ 1 ]
    if Array.isArray result
      result.every allPassed
    else
      result == true

buildClientBundle = ->
  built = await esbuild.build
    entryPoints: [ "build/browser/test/client/index.js" ]
    bundle: true
    write: false
    format: "esm"
    platform: "browser"
  built.outputFiles[ 0 ].text

htmlPage = """
  <!doctype html>
  <html>
    <head><meta charset="utf-8"></head>
    <body>
      <script type="module" src="/test.js"></script>
    </body>
  </html>
"""

start = ( port ) ->
  run = pipe [
    Mimic.browser
    Mimic.context
    Mimic.page
    Mimic.console Mimic.report.console
    Mimic.error Mimic.report.error
    Mimic.goto "http://localhost:#{ port }/"
    Mimic.waitFor ( -> ( window.__test? ) || ( window.__testError? )),
      timeout: 10000
    Mimic.evaluate ->
      results: window.__test
      error: window.__testError
  ]
  run()

finish = pipe [
  K.down
  Mimic.close
]

do ->

  script = await buildClientBundle()

  app = express()
  app.get "/", ( _req, res ) ->
    res.type "html"
    res.send htmlPage
  app.get "/test.js", ( _req, res ) ->
    res.type "application/javascript"
    res.send script
  app.get "/favicon.ico", ( _req, res ) ->
    res.status 204
    res.end()

  server = await new Promise ( resolve ) ->
    s = app.listen 0, -> resolve s

  { port } = server.address()

  payload = null
  runnerError = null
  stack = null

  try
    stack = await start port
    [ _rest..., payload ] = stack
  catch error
    runnerError = error
  finally
    if stack?
      await finish stack
    server.close()

  passed = false

  if runnerError?
    print await test "Wayland Browser Runner", -> throw runnerError
  else if payload?.error?
    print await test "Wayland Browser Execution", ->
      throw new Error payload.error.message
  else if payload?.results?
    print payload.results
    passed = allPassed payload.results
  else
    print await test "Wayland Browser Results", ->
      throw new Error "Missing browser test results"

  process.exit if passed then 0 else 1
