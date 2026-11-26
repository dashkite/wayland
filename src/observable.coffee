import $ from "@dashkite/zest"
import once from "./helpers/once"
import Handle from "./handle"
import reactive from "./reactive"

key = Symbol import.meta.url

observable = once key, ( base = Handle ) ->

  class extends reactive base

    @[ key ]: observable

    @classGetters

      observe: ->

        handler = -> @channel.send name: "modify"

        attributes: ( names ) =>
          @start ->
            bound = handler.bind @
            ( $ @dom )
              .modify
              .attributes names, bound

        children: =>
          @start ->
            ( $ @dom )
              .modify
              .children handler.bind @

        descendents: =>
          @start ->
            ( $ @dom )
              .modify
              .descendents handler.bind @

    @modify: ( handler ) ->
      @handlers.modify ?= []
      @handlers.modify.push handler

export { observable }
export default observable