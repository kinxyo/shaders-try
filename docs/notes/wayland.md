# Wayland (via zig-wayland-native)

Wayland is a socket to the compositor. The compositor is the server and the program is the client. It behaves like a stateful API: requests go out, and events come back whenever the server chooses. Events are not direct replies to requests.

## Handles, requests, events

- `wl.Registry{ .id = 2 }` and the other protocol structs are typed integers: client-side handles to objects that live in the compositor. The type stops a request being sent to the wrong kind of object.
- A method like `registry.bind(...)` is a request. It allocates a new object id and writes bytes to the socket.
- An event is the server calling back. The session reads the header, finds the object and opcode, and `Event.decode` turns that into a typed union value. The handler then switches on it.
- The protocol structs are generated from Wayland's protocol XML, so nobody writes them by hand. Each one has an `interface` table (name, version, argument kinds), an `Event` union and the request methods.
- `Foo.interface` is a `pub const` inside the struct: static read-only data, one per type. `&Foo.interface` is a pointer to that table. The mutable state is the per-connection `Session`, which holds the table of live object ids.

## The four lines that start everything

```zig
const registry = try (wl.Display{ .id = .display }).getRegistry(s);
try conn.setListener(registry, &state, onRegistryEvent);
try conn.roundtrip();
```

| call | touches the socket? | what it does |
|---|---|---|
| `getRegistry(s)` | yes, sends | allocates id 2 and sends `get_registry(new_id=2)` to `wl_display` (id 1) |
| `setListener(...)` | no | stores `(object id -> handler, context)` locally (`setUserData`) |
| `roundtrip()` | yes | sends `sync`, then loops `dispatch()` until the callback's `done` arrives |

**Why `roundtrip`:** the registry answers with a stream of `global` events, one per feature (name, interface string, version). The compositor handles requests and sends events in order, so when `done` arrives, every `global` before it has already reached `onRegistryEvent`. After that, `state.compositor` and the other fields are filled. Without it, the code would continue with them still `null`.

**Why the registry is a stream:** it is a capability list. Picking by key is the `if eql(global.interface, "wl_compositor")` chain, and `bind` means "give me this one". It arrives as events, not as one response.

## The three globals

- `wl_compositor`: creates surfaces. A `wl_surface` is a rectangle of pixels with no meaning (a cursor image is one too).
- `wl_shm`: shared memory for the pixels.
- `xdg_wm_base` (xdg-shell, "wm" = window management): turns a surface into a window. The chain is `createSurface` -> `getXdgSurface(surface)` -> `getToplevel()` (title, app id, size, close). It also sends `ping` events, which must be answered with `pong(serial)`. If they aren't, the compositor treats the window as frozen.

## Ordering rules

- Roundtrip before using anything bound in the registry handler.
- Do not attach a buffer until the first `configure` has arrived and been acknowledged. The compositor sends that `configure` in reply to the first empty `commit`.
- Keep the event loop responsive, so `ping` is answered.

## Learning method

Read the example and write each step in my own words, then rewrite it from memory without copying, with the flow as comments first. The comments say why (the ordering), not only what. Use goto-definition into the library for `Shm`, `BufferPool` and `Presenter`. Once it works, break it on purpose (skip the ack, skip the roundtrip) to see the protocol errors.
