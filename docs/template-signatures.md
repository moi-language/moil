# Compile-time callback signatures

Use a static method and import the pack marker from the standard library.
The compiler recognizes the method macro. No keyword is required.

```moi
import moilang.library.meta.template.ParameterPack

class Command {
    @CompilationTime(source = "line", pattern = "<{name:identifier}:{type:type}>", delimiter = " ", target = "run")
    public static method register(line: string, run: func(ParameterPack) -> int32): func(ParameterPack) -> int32 {
        return run
    }
}
```

```moi
let run = Command.register("create <name:string> <age:int32>", (name, age) -> {
    if name == "Yuri" { return age }
    return 0
})
return run("Yuri", 42)
```

The marker splices zero or more types into a callable at its declared
position. For example, `func(bool, ParameterPack, int32) -> void` keeps
both fixed arguments. Labels are positional by default. Set `names = "exact"`
to validate captured lambda labels. Explicit annotations constrain generic
inference. If the remaining parameters do not determine a type argument,
supply it at the call site.

A method that returns a callable must take the target last and have only
`return targetName` in its body. This preserves the specialized signature
when the caller stores and invokes the callback. It does not generate a
dispatcher, parse runtime values or turn the placeholder into a runtime
argument list. The routing example only binds a handler.

## Segment grammar

The first pattern byte selects the segment delimiter unless an explicit
single-byte delimiter is supplied. Each segment independently matches
zero or one occurrence of the following grammar.

```text
opener {label:identifier} separator {otherLabel:kind} [?] suffix
```

- The nonempty literal opener has at most 64 bytes. The separator is one
  non-identifier byte. The two field labels must differ.
- A segment without the complete opener is static. Once the opener
  matches, the entire segment must validate, including its literal suffix.
  A leading backslash escapes a segment (write two in the source string).
  Two opening braces at the start of a pattern make the first one literal.
- Identifiers follow the lexer. Duplicate captured names are errors.
  The second field accepts `type` or `typeName` for visible types, including
  nested generic instances. Other kinds are `integer` (optional minus and
  decimal digits, mapped to int64), `boolean` (true or false, mapped to bool)
  and `string` (nonempty segment text).
- A question mark after the second field makes the separator and value
  optional together. Supply `defaultType = "string"` or another visible type.
  A present separator always requires a value.
- Inputs can be string literals, earlier immutable local bindings and
  concatenations. Keep individual identifiers and type spellings in one
  literal. Limits are 16 KiB, 1,024 expression visits, expression depth 32,
  generic nesting depth 16 and 128 captures per call.

Examples include `/:{name:identifier}:{type:typeName}` for paths,
`;@{key:identifier}={value:type}?` for options with a default and
`{{key:identifier}:{value:type}}` with a space delimiter for format fields.
Format fields currently type a callback. Direct heterogeneous varargs
are outside this implementation.

## Verification

Run `python3 scripts/test-template-signatures.py path/to/moil` with a
compiler built from this branch. The [example](../bootstrap/fixtures/projects/pathTemplate/Main.moi)
returns 42 after invoking both specialized callbacks.

## HTTP preview

Use `moilang.library.net.routing.HttpRoute` for GET, POST, PUT, DELETE,
PATCH, CONNECT, HEAD, OPTIONS and TRACE. The old Route.POST entry point
remains available. Each declaration returns a typed handler. Bind that
value in the application's router. The library does not start a listener
or enable any verb on a network interface.

```moi
import moilang.library.core.Option
import moilang.library.net.routing.HttpRequest
import moilang.library.net.routing.HttpRoute
import moilang.library.net.routing.HttpReply

let get = HttpRoute.GET<User>("/users/:id:int32?/:page:int32", (request, id, page) -> {
    let pageNumber = page.valueOr(1)
})
let request = HttpRequest<User>("/users/42", user)
get(request, 42, Option<int32>())
get(request, 42, Option.of<int32>(2))
let response = HttpReply.text("Olá")
```

The declaration sets `optionalFrom = "?"` and `wrapper = "Option"`.
The boundary is template syntax and does not parse query strings. It may
occur once and requires at least one subsequent capture. All captures
after it stay in the signature in order, each wrapped in the chosen
single-argument type. Pass an empty option for a missing path value.

HttpReply.text and HttpReply.json generate status 200, Content-Type and
a UTF-8 byte Content-Length. Supply a serialized document to json.
HttpReply.head sends the text representation headers alone. noContent
sends a 204 without a body or Content-Length. Pass the resulting string
to HttpSockets.write and follow its backpressure contract.

## Router and nested resources

```moi
let router = HttpRouter<User>()
let api = RouterGroup<User>(router, "/api")
let users = api.group("/users")
users.on("GET", "/", (req, args) -> { return HttpReply.text("list") })
let posts = users.group("/:user:string/posts")
posts.on("GET", "/:post:string", (req, args) -> {
    return HttpReply.text(args[0] + "/" + args[1])
})
let response = router.dispatch("GET", HttpRequest<User>("/api/users/ana/posts/42", user))
```

An existing Route<T> can be registered using router.add(route) or
users.add(route). Check the boolean result. Groups share one registry.
A child path of "/" refers to its group. Group prefixes must be absolute.
The optional boundary belongs on the final route. Dispatch removes the query,
prefers more literal matches, breaks ties by registration order and returns
404 on a miss. Structural duplicates for the same verb are rejected.

The heterogeneous registry uses one uniform adapter signature. It passes
raw strings in path order, omitting absent trailing segments. Type labels
are descriptive at this boundary. Decode and validate before invoking a
typed HttpRoute handler. An adapter returns the complete response, such as
HttpReply.text(value). No socket or listener is created by registering routes.
