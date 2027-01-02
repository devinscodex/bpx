# Blood beside C, Rust, assembly, Python and the browser

bpx and [BloodClock](https://github.com/devinscodex/bloodclock) are a working program written in [Blood](https://github.com/anomalyco/blood).
This page records how it measures up. Every number here comes from a script in
`bench/lines/`; rerun them rather than trust the table.

## One line, six ways

The job: draw an 8 px anti-aliased line with round ends, corner to corner, into a
440x440 RGBA buffer. Each version does the same arithmetic in the same order.

| Version | Time per line | Lines of code | Pixels |
|---|---|---|---|
| C, clang 18 -O3 | 332 us | 31 | identical |
| Rust 1.101, safe code | 345 us | 39 | identical |
| assembly, x86-64 scalar SSE | 354 us | 163 | identical |
| **Blood 0.0.27 --release** | **363 us** | **37** | identical |
| C, gcc 13 -O3 | 431 us | 31 | identical |
| Python 3, no packages | 222 ms | 32 | identical |

Intel Core Ultra 5 125H, WSL2, native CPU target, floating-point contraction off
for C. Best of five rounds of 2,000 calls (Python: one round of 3). "Identical"
means the bytes of the buffer hash the same. Line counts are the kernel only,
without blank lines and comments.

What it shows, for this kernel:

- Blood is within 10% of clang and level with Rust and hand-written assembly,
  with bounds-checked slices and no unsafe code.
- The assembly is four times as long and no faster: scalar SSE by hand is what
  the compilers already emit.
- One kernel on one machine is not a language benchmark. It says nothing about
  allocation, concurrency or compile times.

## The algorithm mattered more than the language

The version above tests every pixel of the line's bounding box, which for a
diagonal is mostly empty. Limiting each row to the columns near the line
(`bpx.line` today) gives the same pixels:

| Where | Every pixel | Near the line only |
|---|---|---|
| native | 363 us | 51 us |
| WebAssembly (Edge) | 1,161 us | 88 us |

## Against the browser's renderer

The same line in headless Edge:

| Renderer | Time per line |
|---|---|
| Canvas 2D, GPU | 10 us |
| Canvas 2D, CPU (`willReadFrequently`) | 13 us |
| bpx.wasm | 88 us |

Canvas is still 7 to 9 times faster. It is Skia: years of work on exactly this,
with SIMD and solid-span filling that bpx does not do yet. Its edge smoothing
differs, so only time is compared. CSS has no call to time for one shape.

## One renderer, many callers

`bpx/abi.blood` is 27 lines of `@export`. From it `blood build --emit cdylib`
writes a shared library and its C header, and the wasm target writes a module.
`examples/test.sh` draws one picture from C, Rust, Python, assembly and
JavaScript and checks all five come out byte for byte the same.

## What Blood has been like

For:

- The renderer is pure functions over a slice: no allocation, testable without a
  window, and the same source builds for Windows, Linux and wasm.
- `@export` plus `--emit-header` gives other languages access with no binding code.
- Effects (`needs { bpx.Window }`) keep the platform out of the renderer.

Against, at 0.0.27:

- The runtime's block cache and `std.sys` file and environment calls cost about
  2.5 MB on Windows; BloodClock calls Win32 itself and sets the undocumented
  `BLOOD_RT_NOCACHE`.
- There is no Windows UI short of the GPU-based `pkg/ui`, so window, menus,
  gallery and calendar are C. BloodClock is still more C than Blood; moving logic
  across is ongoing.

## Next

1. Fill the solid inside of a line without a square root, then use `simd<f32, 4>`
   for blending. Target: within 2x of Canvas on the CPU.
2. Draw rows in parallel for large images.
3. Move settings, themes and date arithmetic from C into Blood.
