# Bloodpixel (bpx)

A small software-rendered UI engine written in
[Blood](https://github.com/anomalyco/blood), for desktop and web. It draws into a
buffer you own and puts that buffer on screen. No GPU, no allocation while drawing.

## From any language

The renderer has a C interface (`bpx/abi.blood`). `blood build bpx --emit cdylib
--emit-header dist/bpx.h -o dist/libbpx.so` makes the library and header; the
wasm target makes `bpx.wasm`.

| Caller | Example |
|---|---|
| Blood | `examples/paint/` |
| C | `examples/c/main.c` |
| Rust | `examples/rust/main.rs` |
| Python | `examples/python/drop.py` |
| x86-64 assembly | `examples/asm/drop.s` |
| WebAssembly, HTML5, CSS3 | `examples/web/` (serve the repo over HTTP) |

`examples/test.sh` runs them all and checks they draw the same bytes. Speed
beside C, Rust, assembly, Python and Canvas 2D: [CASESTUDY.md](CASESTUDY.md).

## Layout

| Path | What it is |
|---|---|
| `bpx/bpx.blood` | the renderer: pure functions over a pixel buffer, any target |
| `bpx/window.blood`, `bpx/win.c` | the Windows window behind them |
| `app/` | application window: pen input, picture view, menu, dialogs |
| `examples/paint/` | a small drawing program over `app/` |

The first application, BloodClock, lives in
[devinscodex/bloodclock](https://github.com/devinscodex/bloodclock).

## Drawing

A buffer is premultiplied RGBA, four bytes a pixel, rows from the top, `w` pixels
wide; the height follows from its length. Coordinates are `f32` pixels. Every
call clips to the buffer. Images you pass in are straight (not premultiplied) alpha.

| Call | Draws |
|---|---|
| `clear(mut out)` | transparent black everywhere |
| `line(mut out, w, x0, y0, x1, y1, width, ink)` | anti-aliased line with round ends; equal ends give a disc |
| `image(mut out, w, src, sw, sh, cx, cy, k, angle)` | image centred on a point, scaled by `k`, turned clockwise (radians) |
| `sprite(mut out, w, src, sw, sh, ax, ay, cx, cy, k, angle)` | the same about a pivot `(ax, ay)` in the image |
| `sprite_bounds(sw, sh, ax, ay, cx, cy, k, angle)` | the area that `sprite` covers, for partial redraws |

## Window (Windows)

One borderless, per-pixel-alpha window per process, dragged from anywhere.
`bpx.Window` provides `open`, `present` (whole buffer in, changed rectangle
shown), `wait` (sleeps; returns 0 on time out, else `CLOSE`, `MOVED`, `MENU`
for a right click, or `APP` when `WM_APP` is posted to it), `position`, `topmost`, `handle`, `now_ms` and `log_to`.
Fully transparent pixels let clicks through.

## Application window (Windows)

The `app` package is for programs with an ordinary window: resizable, with a
menu bar, per-monitor DPI, and pen, mouse and touch input. It is separate from
`bpx.Window`, so programs that do not use it link none of it. `examples/paint/`
uses all of it. Add `Dep { name: "app", allow_ffi: true }`, provide `app.Window`
and `app.Desktop`, and for a program without a console add
`ffi: Ffi { windows: Link { ld_flags: ["-Wl,/SUBSYSTEM:WINDOWS"] } }`.

```blood
if !app.open("Paint", 960u32, 640u32, 0u32) { return }   // or app.MAXIMIZED
let e = app.no_event()
while true {
    app.Window.next(mut e)
    if e.kind == app.CLOSE { break }
}
```

| Call | Does |
|---|---|
| `open(name, width, height, flags)` | show the window; client size at 96 DPI, 0 for the system's choice |
| `app.Window.next(mut e)` | wait for the next event |
| `app.Window.client(mut w, mut h, mut dpi)` | client size in pixels and DPI |
| `title(text)`, `app.Window.cursor(app.CROSS)` | window title; `ARROW` or `CROSS` |
| `app.Window.present(pixels, w, h, v, area)` | draw `area` of the client from an opaque RGBA picture through `View` `v` |
| `app.Window.strip(pixels, w, h)` | an opaque RGBA image in the top left corner, for a tool bar |
| `submenu(label)`, `item(id, label)`, `separator()`, `check(id, on)` | the menu bar; choosing an item sends `MENU` with `code` = `id` |
| `ask(question)` | `YES`, `NO` or `CANCELLED` |
| `message(words)` | a message box |
| `pick_file(save, "PNG picture\|*.png")` | open or save dialog; `.None` when cancelled |
| `save_file(path, data)` | replace a file in one step; `false` when it could not be written |

**Events** (`app.Event`): `DOWN`, `MOVE` (in contact), `HOVER`, `UP`, `CANCEL`
(the window lost the pointer; no position), `KEY`, `WHEEL`, `MENU`, `RESIZE`
(measure and redraw) and `CLOSE`. Pointer events carry `x`, `y`, `id`, `tool`
(`MOUSE`, `PEN`, `ERASER`, `TOUCH`), `buttons`, `mods` (`CTRL`, `SHIFT`, `ALT`,
`SPACE`), `has_pressure` and `pressure` (0..1), `tilt_x`, `tilt_y`, `rotation`
and `time_us`; every coalesced sample arrives. `KEY` carries the virtual key in
`code`, also with Alt held, so check `mods` before treating it as a shortcut.
`WHEEL` carries notches in `wheel`.

**View**: `zoom`, the picture point `ox`, `oy` at the canvas's top left, `mirror`,
the canvas's `left` edge (the tool bar's width) and the `background` colour.
`picture_x`, `picture_y`, `anchor`, `zoom_to`, `fit` and `client_rect` convert
between client and picture and give the area to redraw. Zoomed out, pixels are
averaged 2x2.

The window keeps what was presented and repaints itself. While Windows runs its
own loop (dragging the window's edge, an open menu) the program receives no
events and the picture is not redrawn to a new size until the loop ends.
Pen input has not been tried with a real pen.

## Write a program

Add a folder beside `bpx/`, list it in `workspace.blood`, and give it a
`package.blood`:

```blood
Package {
    name: "dot"
    version: "0.1.0"
    entry: "dot.main"
    deps: [ Dep { name: "bpx", allow_ffi: true } ]
}
```

`dot/main.blood`:

```blood
namespace dot

pub fn main() {
    provide { bpx.Window } {
        run()
    }
}

fn run() needs { bpx.Window } {
    let face: Vec<u8> = std.Vec.filled(200u64 * 200u64 * 4u64, 0u8)
    bpx.line(mut face, 200u64, 100.0, 100.0, 100.0, 100.0, 160.0, bpx.Color { r: 180u8, g: 0u8, b: 30u8 })
    if bpx.Window.open(200u32, 200u32, 100i32, 100i32) == 0u32 { return }
    bpx.Window.present(face.view_of(), 0u32, 0u32, 200u32, 200u32)
    while bpx.Window.wait(1000u32) != bpx.CLOSE {}
}
```

Right click returns `MENU`; close with Alt+F4. On Windows: `blood build dot.main --release`.

## Build and check

```sh
blood test          # includes an exact-pixel test of the renderer
blood bench bpx     # timings below
./build.sh [/mnt/c/...]   # tests, and from WSL the Windows paint example
```

The Windows build needs Blood, LLVM and Visual Studio Build Tools on Windows.
Built with Blood 0.0.27.

## Speed

Median on one desktop core, release build, 440x440 buffer:

| Draw | Time |
|---|---|
| clear | 3 us |
| 8 px diagonal line | 0.28 ms |
| 150x12 sprite, scaled and turned | 0.08 ms |
| 314x314 image scaled to cover the buffer | 4 ms |

Large scaled images are the expensive case: draw them once into a base buffer and
copy it, as the clock does.

## Not there yet

Desktop text, widgets, text input, Linux.

## Calendar and alarms (Windows)

Right-click the clock: **Calendar**, **Alarms** to add or delete. Click the calendar's header (or press Space) to cycle month, year and year planner; the arrows or the wheel change month or year, and Home returns to today. The line at the foot shows the events of the day under the pointer.

Click a day, or just start typing on the calendar, and write the event in the box: `2:30pm Dentist` or `14:30 Dentist` rings at that time, a line without a time is an all-day event. **Edit** sets repeats and reminders.

Events are kept in `%APPDATA%\bpx\calendar.ics`; what the clock does not understand in it is left as it was. **Import calendar file...** reads an `.ics` file: importing an event again updates it, `TZID` times are shown in local time by the file's own time zone definitions, weekly rules may name several days, and other repeat rules (such as "second Tuesday") show on the first date only. An event shows on its start date only, even if it lasts several days.
Reminders ring like alarms (an all-day event is timed from midnight); one for a single event missed while the clock was closed rings at the next start, those of repeating events only while it runs.
The calendar sits under the clock and follows it; untick **Attach calendar to clock** to drag it anywhere.
Alarms, reminders and the timer ring in a window with **Snooze 10 min** (kept as a one-time alarm) and **Dismiss**.
Alarms are lines of `%APPDATA%\bpx\alarms.txt` (`once 2027-01-02 14:00 text`, `daily 07:30 text`) and ring
only while the clock runs; a one-time alarm missed while it was closed rings at the next start.
