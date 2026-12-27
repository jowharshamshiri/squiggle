# squiggle

Reads the small languages inside of SVG's attributes: path data, `points`, transform lists, `viewBox`, `preserveAspectRatio`, numbers, lengths and angles. Path data can be changed and written back. For programs that work on drawings and icons, or draw them; squiggle itself draws nothing.

```rattle
use squiggle::{Matrix, PathWriter, Steps, SvgError};

/// Path data with every point moved to the right.
fn moved(d: &str, by: f64) -> Result<String, SvgError> {
    let matrix = Matrix::translate(by, 0.0);
    let mut out = PathWriter::new();
    for step in Steps::new(d) {
        // It fails only if the first step is no move, and then `step?` has failed before.
        let _ = out.push(&step?.mapped(&matrix));
    }
    Ok(out.finish())
}

// moved("m10 10 h20 a5 5 0 0 1 5 5 z", 100.0)? is "M110 10L130 10A5 5 0 0 1 135 15Z"
```

- **A mistake has a kind and a place,** and what came before it is not lost, since SVG draws that.
- **Nothing is kept:** the readers hold a place in the text and one value, however long the text is.
- **Proved:** every function ends, does not panic, stays in bounds and only allocates, whatever it is given. **Only tested:** that the values are those of the standard, that they are finite, and that what is written reads back the same. See [What is proved](#what-is-proved).

## More examples

```rattle
// The box that a path's corners span. Its curves may lie outside of the box: they bend beyond the corners, though never beyond the box
// that their control points span too. An arc has no control points: `curves` gives it some.
let mut corners: Option<(Point, Point)> = None;
for step in Steps::new(d) {
    let Ok(step) = step else { break };                          // SVG draws what came before a mistake
    let Some(p) = step.end() else { continue };
    let (low, high) = corners.unwrap_or((p, p));
    corners = Some((
        Point::new(low.x().min(p.x()), low.y().min(p.y())),
        Point::new(high.x().max(p.x()), high.y().max(p.y())),
    ));
}

// A transform attribute as one matrix.
let matrix = Matrix::parse("translate(10 20) rotate(45)")?;

// A drawing of 100 by 50, fitted into a page of 210 by 297.
let fit = Fit::parse("xMidYMid slice").unwrap_or(Fit::default());
let matrix = fit.matrix(&ViewBox::parse("0 0 100 50")?, 210.0, 297.0);

// An arc in pieces of 5 degrees, as exact as an f64 is.
if let Some(ellipse) = arc.ellipse(from) {
    let mut turned = 5.0;
    while turned < ellipse.sweep().abs() {
        line_to(ellipse.at(ellipse.start() + turned * ellipse.sweep().signum()));
        turned += 5.0;
    }
}
line_to(arc.to());                                               // also where there is no ellipse: then the arc is a line, or nothing

// "at byte 5: a number is missing", for `15.` is none: a digit has to follow the point
if let Some(Err(error)) = Steps::new("M1 1L15. 20").last() { println!("at byte {}: {error}", error.at()); }
```

## Interface

```rattle
pub struct Point;             // Copy. new(x, y), x(), y()

pub struct Steps<'t>;         // new(&str); Iterator of Result<Step, SvgError>
pub enum Step { Move(Point), Line(Point), Quad(Point, Point), Cubic(Point, Point, Point), Arc(Arc), Close }
impl Step { pub fn end(self) -> Option<Point>;    pub fn mapped(self, matrix: &Matrix) -> Step; }

pub struct Segments<'t>;      // new(&str); Iterator of Result<Segment, SvgError>
pub struct Segment;           // Copy. shape(), is_relative(), start(), end()
pub enum Shape {
    Move(Point), Line(Point), Horizontal(f64), Vertical(f64), Cubic(Point, Point, Point), SmoothCubic(Point, Point),
    Quad(Point, Point), SmoothQuad(Point), Arc(Arc), Close,
}

pub struct Arc;               // Copy. new(radii, rotation, is_large, is_sweep, to), radii(), rotation(), is_large(), is_sweep(), to()
impl Arc {
    pub fn ellipse(self, from: Point) -> Option<Ellipse>;    pub fn curves(self, from: Point) -> Vec<Step>;
    pub fn mapped(self, matrix: &Matrix) -> Step;
}
pub struct Ellipse;           // Copy. center(), radii(), rotation(), start(), sweep(), at(degrees) -> Point

pub struct PathWriter;        // new(), text() -> &str, finish() -> String
impl PathWriter {
    pub fn push(&mut self, step: &Step) -> Result<(), WriteError>;
    pub fn push_segment(&mut self, segment: &Segment) -> Result<(), WriteError>;
}

pub struct Points<'t>;        // new(&str); Iterator of Result<Point, SvgError>
pub struct Numbers<'t>;       // new(&str); Iterator of Result<f64, SvgError>
pub struct Lengths<'t>;       // new(&str); Iterator of Result<Length, SvgError>
pub fn number(text: &str) -> Result<f64, SvgError>;

pub struct Transforms<'t>;    // new(&str); Iterator of Result<Transform, SvgError>
pub enum Transform { Matrix(Matrix), Translate(f64, f64), Scale(f64, f64), Rotate(f64, Point), SkewX(f64), SkewY(f64) }    // matrix()
pub struct Matrix;            // Copy. new(a, b, c, d, e, f), identity(), translate(x, y), scale(x, y), rotate(degrees), parse(&str)
impl Matrix {
    pub fn then(&self, next: &Matrix) -> Matrix;    pub fn apply(&self, point: Point) -> Point;    pub fn parts(&self) -> [f64; 6];
}

pub struct ViewBox;           // Copy. new(x, y, width, height) -> Option<ViewBox>, parse(&str), x(), y(), width(), height(), is_empty()
pub struct Fit;               // Copy. Default, new(x: Align, y: Align, is_slice), stretched(), parse(&str), is_none(), is_slice(), align() -> (Align, Align)
impl Fit { pub fn matrix(self, view: &ViewBox, width: f64, height: f64) -> Option<Matrix>; }
pub enum Align { Min, Mid, Max }

pub struct Length;            // Copy. parse(&str), number(), unit() -> Unit, px() -> Option<f64>
pub struct Angle;             // Copy. parse(&str), number(), unit() -> AngleUnit, degrees()

pub struct SvgError;          // Copy, Debug, PartialEq, Eq. kind() -> SvgErrorKind, at() -> usize; Display, std::error::Error
pub struct WriteError;        // Copy. Display, std::error::Error
```

## Path data

- **`Steps`** is for drawing and measuring: absolute points, `H`, `V`, `S` and `T` made into lines and curves with all their points, relative segments added up.
- **`Segments`** is for changing the text itself: each segment as it was written, with its place. A letter that stands for many gives one segment for each.
- **After a `Close`** the path stands where its subpath began, and a step that is no `Move` begins the next subpath there.
- **One thing is read that the grammar refuses:** a comma behind the last number of a command, as in `M1 1,L2 2` or `M1 1,`. Chromium and WebKit read it too, and Firefox does not. squiggle never writes it.

**Arcs** stay as they are written in `Steps` and `Segments`, wrong numbers and all. The standard's corrections are made by `ellipse`, `curves` and `mapped`. **`ellipse(from)`** gives the ellipse that the arc from `from` runs on: its center, the corrected radii, the rotation, and the angles
where the arc starts and how far it goes, all in degrees. Use it to draw or measure an arc to any precision; `curves` is made from it.

| An arc | `ellipse(from)` | `curves(from)` | `mapped(matrix)` |
|---|---|---|---|
| In general | Center, radii and angles | One to four cubic curves, each a quarter turn or less, that stray from the ellipse by at most 0.03% of the larger radius | An arc again: radii, rotation and direction are computed anew. A matrix that only moves changes none of them |
| With a radius below 0 | As if it were above | As if it were above | The same |
| With radii too small to reach its end | They grow in proportion until they do | They grow in proportion until they do | They stay too small, in proportion |
| With a radius of 0, or so flat that no `f64` tells it from a line | None | A line | With a radius of 0 a line, else an arc. If the matrix only moves, the arc as it is, but for its end |
| To where it begins, `from == arc.to()` | None | Nothing | An arc to where it begins |
| Through a matrix that mirrors | | | It runs the other way around |
| Through a matrix that flattens the plane, as `scale(1 0)` | | | **A line to its end.** What lay beyond its ends is lost: to keep it, map its `curves` |

## Writing

- A number has the fewest digits that read back as the same `f64`, `-0` and all, and an exponent from 10¹⁵ on and below 0.00001. A space parts two numbers, unless a minus sign does. Flags stand apart.
- `push` writes a step with a capital letter, `push_segment` a segment as it was, relative or short.
- **Path data begins with a move.** Another first step is refused with `WriteError`, and the text stays as it was. After it, any step may follow any other.
- squiggle rounds nothing. To write fewer digits, round the points first; do it on steps and not on relative segments, whose errors add up.

## The other languages

- **`Points`:** after an odd last number, `SvgErrorKind::OddNumber`, SVG draws the points before it. After another mistake [the standard is not settled](https://github.com/w3c/svgwg/issues/764), and browsers draw nothing.
- **`Matrix::parse`:** the last function of a list is the first that a point goes through. One mistake makes all of it wrong, and an empty list is `identity`. `Transforms` gives the functions one by one. `then` puts two matrices in the order that a point
  goes through them. This is the attribute's language: the CSS property `transform` has units, `translateX` and more.
- **`ViewBox`:** a width or height below 0 is a mistake. One of 0 is none, but `is_empty`, and SVG draws nothing.
- **`Fit`** is `preserveAspectRatio`. `Fit::default()` is `xMidYMid meet`, which holds where the attribute is missing or wrong, and `Fit::stretched()` is `none`. `defer` of SVG 1.1 is gone from the standard and a mistake.
- **`Length`:** a number alone, `px`, `in`, `cm`, `mm`, `Q`, `pt`, `pc`, `%`, `em`, `ex`, `ch`, `rem`, `vw`, `vh`, `vmin` and `vmax`, in capitals or not. In `1em` and `1ex` the `e` begins the unit, and `1e3em` is 1000 em. `px` is None where the length depends
  on something else.
- **`Angle`:** a number alone, which is degrees, `deg`, `grad`, `rad` and `turn`.
- **White space** may stand around every attribute, as browsers have it; Firefox refuses it around `preserveAspectRatio`.

## Numbers

A number is the nearest `f64`, which keeps 15 digits. **None is infinite:** a number beyond the largest `f64` becomes that, in what is read, what is computed and what you give. A NaN becomes 0. `Point::new`, `Matrix::new`, `ViewBox::new` and `Arc::new` see to it, so no later function
meets one. An arc whose radii differ by a factor beyond 10³⁰⁸ loses the smaller one, and one whose radius would have to grow beyond the largest `f64` has an `ellipse` that misses its ends. An enum's own numbers, as in `Transform::SkewX(x)`, are checked by `matrix`.

`rotate` is exact at each multiple of 90 degrees. `skewX(90)` is large and not infinite.

## Mistakes

| `SvgErrorKind` | When |
|---|---|
| `MissingMove` | Path data does not begin with `M` or `m` |
| `UnknownCommand` | Neither a command nor a number that goes on with the last one. After `Z` no number does |
| `MissingNumber` | A number was wanted. `1.` is none |
| `BadFlag` | A flag of an arc is neither `0` nor `1` |
| `StrayComma` | A comma that parts nothing: before the first, behind the last, or a second one |
| `OddNumber` | The last number of `points` has no partner |
| `UnknownFunction`, `MissingBracket`, `WrongCount` | In a transform list |
| `UnknownUnit`, `UnknownWord` | In a length or angle, or in `preserveAspectRatio` |
| `NegativeSize` | In `viewBox` |
| `Extra` | More text behind the end |

`at` is a byte of the text. An error holds nothing of the text itself.

## Limits

- **None on length or count.** Time grows as the text does, also for a text that is made to be slow: numbers of a million digits, a million segments or functions.
- **Memory:** the readers take none. `curves` makes a list of at most four steps, of which twice as much may be set aside. `PathWriter` holds its text, which doubles when it is full: up to twice its length is set aside, and three times for a moment while it grows.
- **What is written can be longer than what was read.** A number has at most 25 bytes. `h1h1…` written as steps gives up to 25 times the text, and arcs written as curves up to 60 times. If the text comes from a stranger, look at the length of `text()`.

## What is proved

`rack build` checks these claims, with Rattle toolchain 0.27.376.

- **Total:** every function, the `Display` of errors among them, ends, does not panic and stays in bounds, whatever it is given, and does nothing beside its result but allocate. Allocation can still fail when memory runs out.
- **Readers end:** each item leaves less of the text.

**Only tested:**

- That values and mistakes are those of the standard. `conformance/` reads the attributes of published cases, 905 in all: those of [web-platform-tests](https://github.com/web-platform-tests/wpt) at `6b199f22` on reading paths and points, those of the W3C's SVG 1.1 test suite in it on paths,
  polygons, transforms and `viewBox`, and those of [resvg](https://github.com/linebender/resvg) at `41e156d1` on paths, polygons and transforms. The cases are pages and pictures for a browser, so only the texts are theirs: what each should give was worked out by a second reader. Lengths of
  paths, animation, the DOM and what is drawn are left out, so this is no claim to pass those test suites.
- That every number is finite: with matrices of the largest numbers, a rotation by 10³⁰⁸ and products of a thousand scales.
- That what is written reads back the same to the last bit, for random steps with random and with hard numbers.
- That an arc's ellipse goes from one of its ends to the other, for sizes from 5 · 10⁻³²⁴ to 10³⁰⁸, that curves lie on it, and that an arc's curves, mapped, are those of the mapped arc.
- That time grows as said above.

`tools/mutants.sh` breaks squiggle in 113 places, one at a time, and a test fails for each.

Rattle is experimental research software: a proof is checked by that toolchain, under the assumptions that the toolchain's proof report
states. A program built with proofs off has only the tests.

## Standard

[SVG 2](https://w3c.github.io/svgwg/svg2-draft/), the editor's draft in [svgwg](https://github.com/w3c/svgwg) at `d34127e2c13bd29b46735ec152617db995210cd6`, and for transform lists [CSS Transforms 1](https://drafts.csswg.org/css-transforms-1/#svg-syntax) in
[csswg-drafts](https://github.com/w3c/csswg-drafts) at `fbcb8f4a4c3f7dbd37fece6253854d61ec59d34a`. Where it differs:

- The comma behind a command, [above](#path-data).
- Numbers beyond an `f64`, above. Browsers hold 32 bits and take `1e39` for a mistake.
- A number may have an exponent everywhere, which the grammar of path data leaves out and browsers read.

## What it does not do

- **Draw, or measure curves:** no flattening, strokes, fill, lengths of paths or boxes of curves.
- **Colors, paint, `url()`, ids, CSS:** `calc()` and the CSS property `transform` among it.
- **Read XML.** Give it the value of an attribute, with references such as `&#x20;` already read.
- **Make path data smaller:** it rounds nothing and joins no commands.

## Licence

Apache-2.0. The can has nothing else in it. In the repository, `conformance/wpt` is under the 3-Clause BSD License, its folder `import` under the W3C's own, and `conformance/resvg` is under Apache-2.0; the licences are beside them.
