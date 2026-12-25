#!/bin/bash
# Copyright 2026 The squiggle contributors
# SPDX-License-Identifier: Apache-2.0

# Shows that squiggle's tests find defects: breaks one thing in each of many copies of the can, and checks that the test named for
# it fails. The copies are packages of one build, which runs JOBS actions at a time (default 4).
#
#   tools/mutants.sh WORK [NAME...]
#
# WORK, which must not exist, gets the copies and the logs. NAMEs run only those defects. The tests run with proofs off, since no
# contract says what SVG is.

set -euo pipefail
root=$(dirname "$(dirname "$(realpath "$0")")")
[ $# -ge 1 ] || { echo "usage: $0 WORK [NAME...]" >&2; exit 2; }
[ ! -e "$1" ] || { echo "error: $1 exists" >&2; exit 1; }
mkdir -p "$1"
work=$(realpath "$1")
shift
only=" $* "
names=()
finders=()

is_wanted() { [ "$only" = "  " ] || [[ $only == *" $1 "* ]]; }

# copy NAME: a package with the can's code, whose proofs are off.
copy() {
  mkdir "$work/$1"
  cp -r "$root/src" "$root/specs" "$root/proofs" "$work/$1/"
  sed -E 's/^(rattle_library|rattle_test)\($/&\n    proved = False,/' "$root/BUILD.bazel" > "$work/$1/BUILD.bazel"
}

# mutant NAME TEST FILE OLD NEW: OLD must be in FILE exactly once.
mutant() {
  local name=$1 test=$2 file=$3 old=$4 new=$5 source rest
  source=$(cat "$root/src/$file"; echo .)
  source=${source%.}
  rest=${source#*"$old"}
  [ "$rest" != "$source" ] || { echo "error: $name: $file has no such text" >&2; exit 1; }
  [ "${rest#*"$old"}" = "$rest" ] || { echo "error: $name: $file has that text more than once" >&2; exit 1; }
  grep -F "fn $test()" "$root/src/tests.rt" > /dev/null || { echo "error: $name: there is no test $test" >&2; exit 1; }
  is_wanted "$name" || return 0
  names+=("$name")
  finders+=("$test")
  copy "$name"
  printf '%s' "${source/"$old"/"$new"}" > "$work/$name/src/$file"
}

cp "$root/MODULE.bazel" "$work/"
copy unbroken

mutant held-infinite no_number_is_infinite real.rt 'if number > f64::MAX {' 'if false {'
mutant held-least no_number_is_infinite real.rt '} else if number < f64::MIN {' '} else if false {'
mutant held-nan no_number_is_infinite real.rt '    } else {
        0.0
    }
}

/// The sum' '    } else {
        1.0
    }
}

/// The sum'
mutant mirrored steps_are_absolute real.rt 'real(at) + (real(at) - real(from))' 'real(at) - (real(at) - real(from))'
mutant quarter-one matrices_are_made real.rt '1 => (c, -s)' '1 => (c, s)'
mutant quarter-two matrices_are_made real.rt '2 => (-s, -c)' '2 => (s, -c)'
mutant quarter-three matrices_are_made real.rt '_ => (-c, s)' '_ => (-c, -s)'
mutant turn-back matrices_are_made real.rt 'if rest < real(0.0) { -sine }' 'if false { -sine }'
mutant space-ff numbers_are_read scan.rt ' || c == 0x0C' ''
mutant point-alone numbers_are_read scan.rt 'if end == point {' 'if false {'
mutant number-sign numbers_are_read scan.rt '    let first = sign(b, at);' '    let first = at;'
mutant exponent-capital numbers_are_read scan.rt ' || has(b, end, b'"'"'E'"'"')' ''
mutant exponent-unit units_are_read scan.rt 'if stop > power {' 'if stop >= power {'
mutant sign-plus numbers_are_read scan.rt 'has(b, at, b'"'"'+'"'"') || has(b, at, b'"'"'-'"'"')' 'has(b, at, b'"'"'-'"'"')'
mutant number-comma numbers_are_read scan.rt 'if has(b, at, b'"'"','"'"') { SvgErrorKind::StrayComma }' 'if false { SvgErrorKind::StrayComma }'
mutant finish-extra numbers_are_read scan.rt 'if end < b.len() { Err' 'if false { Err'
mutant list-comma-first lists_are_read scan.rt 'if is_first || next' 'if next'
mutant list-comma-last lists_are_read scan.rt 'is_first || next >= b.len()' 'is_first'
mutant list-comma-twice transforms_are_read scan.rt '    if has(b, next, b'"'"','"'"') {
        return Err(SvgError::new(SvgErrorKind::StrayComma, next));' '    if false {
        return Err(SvgError::new(SvgErrorKind::StrayComma, next));'
mutant points-odd points_are_read list.rt 'SvgErrorKind::OddNumber, start' 'SvgErrorKind::MissingNumber, start'
mutant points-swapped points_are_read list.rt 'Point::new(x, y), after' 'Point::new(y, x), after'
mutant unit-inch units_are_read length.rt 'Unit::In => (96.0, 1.0)' 'Unit::In => (72.0, 1.0)'
mutant unit-cm units_are_read length.rt '(9600.0, 254.0)' '(9600.0, 250.0)'
mutant unit-mm units_are_read length.rt '(960.0, 254.0)' '(960.0, 250.0)'
mutant unit-q units_are_read length.rt '(240.0, 254.0)' '(250.0, 254.0)'
mutant unit-pt units_are_read length.rt '(4.0, 3.0)' '(3.0, 4.0)'
mutant unit-pc units_are_read length.rt '(16.0, 1.0)' '(12.0, 1.0)'
mutant unit-percent units_are_read length.rt 'if scan::has(b, at, b'"'"'%'"'"') {' 'if false {'
mutant unit-digit lists_are_read length.rt 'if at >= b.len() || !scan::is_letter(b[at]) {' 'if at >= b.len() {'
mutant angle-grad angles_are_read length.rt 'real(9.0) / real(10.0)' 'real(10.0) / real(9.0)'
mutant angle-rad angles_are_read length.rt 'real(180.0) / real(PI)' 'real(PI) / real(180.0)'
mutant angle-turn angles_are_read length.rt 'AngleUnit::Turn => number * real(360.0)' 'AngleUnit::Turn => number * real(400.0)'
mutant angle-end angles_are_read length.rt '                scan::finish(b, end)?;
                return Ok(Angle' '                return Ok(Angle'
mutant matrix-order matrices_are_made matrix.rt 'transform?.matrix().then(&out)' 'out.then(&transform?.matrix())'
mutant matrix-moves matrices_are_made matrix.rt 'row(na, e, nc, f, ne)' 'row(na, e, nc, f, e)'
mutant matrix-held no_matrix_is_infinite matrix.rt '(held(real(a) * real(x)), held(real(c) * real(y)))' '(f64::from_bits((real(a) * real(x)).to_bits()), f64::from_bits((real(c) * real(y)).to_bits()))'
mutant rotate-center matrices_are_made matrix.rt 'row(a, back_x, c, back_y, x)' 'row(a, back_x, c, back_y, y)'
mutant skew-x matrices_are_made matrix.rt 'Matrix::new(1.0, 0.0, tangent(degrees), 1.0, 0.0, 0.0)' 'Matrix::new(1.0, tangent(degrees), 0.0, 1.0, 0.0, 0.0)'
mutant scale-one transforms_are_read matrix.rt 'if count == 1 { n[0] } else { n[1] }' 'n[1]'
mutant rotate-two transforms_are_read matrix.rt '(count == 1 || count == 3)' 'count <= 3'
mutant translate-three transforms_are_read matrix.rt 'name == "translate" && (count == 1 || count == 2)' 'name == "translate"'
mutant matrix-five transforms_are_read matrix.rt 'name == "matrix" && count == 6' 'name == "matrix"'
mutant argument-comma transforms_are_read matrix.rt 'if scan::has(b, at, b'"'"')'"'"') {
                    return' 'if false {
                    return'
mutant bracket-open transforms_are_read matrix.rt 'if !scan::has(b, open, b'"'"'('"'"') {' 'if false {'
mutant bracket-close transforms_are_read matrix.rt 'if !scan::has(b, at, b'"'"')'"'"') {' 'if false {'
mutant view-negative-width view_boxes_are_read fit.rt 'if width < 0.0 {' 'if false {'
mutant view-negative-height view_boxes_are_read fit.rt 'if height < 0.0 {' 'if false {'
mutant view-new view_boxes_are_read fit.rt '        if width < 0.0 || height < 0.0 {
            return None;
        }
        Some(ViewBox' '        Some(ViewBox'
mutant view-end view_boxes_are_read fit.rt '(height, after) = scan::number(text, fourth)?;
        scan::finish(b, after)?;' '(height, _) = scan::number(text, fourth)?;'
mutant view-empty view_boxes_are_read fit.rt 'self.width > 0.0 && self.height > 0.0' 'self.width > 0.0 || self.height > 0.0'
mutant fit-word fits_are_read fit.rt 'word != "meet" && word != ""' 'false'
mutant fit-length fits_are_read fit.rt 'word.len() != 8 || ' ''
mutant fit-letter fits_are_read fit.rt '!scan::has(b, start, b'"'"'x'"'"') || ' ''
mutant fit-slice boxes_are_fitted fit.rt '(sx < sy) == self.is_slice' '(sx < sy) != self.is_slice'
mutant fit-none boxes_are_fitted fit.rt 'if self.is_none { (Align::Min, Align::Min) }' 'if false { (Align::Min, Align::Min) }'
mutant fit-mid boxes_are_fitted fit.rt 'real(free) / real(2.0)' 'real(free) / real(3.0)'
mutant fit-from boxes_are_fitted fit.rt 'held(real(from) * real(scale))' 'held(real(from))'
mutant fit-page boxes_are_fitted fit.rt 'if view.is_empty() || width < 0.0 || height < 0.0 {' 'if view.is_empty() {'
mutant move-first mistakes_in_paths_have_a_place path.rt 'self.command == 0 && c != b'"'"'M'"'"'' 'false && c != b'"'"'M'"'"''
mutant move-then-line segments_are_as_written path.rt 'b'"'"'M'"'"' => b'"'"'L'"'"',' 'b'"'"'M'"'"' => b'"'"'M'"'"','
mutant move-then-line-relative segments_are_as_written path.rt 'b'"'"'m'"'"' => b'"'"'l'"'"',' 'b'"'"'m'"'"' => b'"'"'L'"'"','
mutant close-then-number mistakes_in_paths_have_a_place path.rt ' && self.command != b'"'"'Z'"'"' && self.command != b'"'"'z'"'"'' ''
mutant flags-together segments_are_as_written path.rt 'letter == b'"'"'A'"'"' && (k == 3 || k == 4)' 'false'
mutant flag-value segments_are_as_written path.rt '(if scan::has(b, at, b'"'"'1'"'"') { 1.0 } else { 0.0 }' '(if scan::has(b, at, b'"'"'1'"'"') { 0.0 } else { 1.0 }'
mutant comma-behind one_comma_behind_a_command_is_read path.rt '            at = scan::comma(b, after);
            k = k.saturating_add(1);' '            k = k.saturating_add(1);
            at = if k < count { scan::comma(b, after) } else { scan::space(b, after) };'
mutant comma-after-close mistakes_in_paths_have_a_place path.rt 'if count == 0 { end } else { at }' 'if count == 0 { scan::comma(b, end) } else { at }'
mutant segment-end segments_are_as_written path.rt '            end = after;
' '            end = at;
'
mutant relative steps_are_absolute path.rt 'if segment.is_relative { p.moved(at) } else { p }' 'if false { p.moved(at) } else { p }'
mutant zero-sign steps_are_absolute path.rt 'if segment.is_relative { p.moved(at) } else { p }' 'p.moved(if segment.is_relative { at } else { Point::new(0.0, 0.0) })'
mutant close-returns steps_are_absolute path.rt '(Step::Close, start, start, start, Last::Other)' '(Step::Close, at, start, start, Last::Other)'
mutant move-start steps_are_absolute path.rt '(Step::Move(to), to, to, to, Last::Other)' '(Step::Move(to), to, start, to, Last::Other)'
mutant smooth-after-other steps_are_absolute path.rt 'if self.last == Last::Cubic {' 'if true {'
mutant smooth-quad-after-other steps_are_absolute path.rt 'if self.last == Last::Quad {' 'if true {'
mutant smooth-quad-control steps_are_absolute path.rt '(Step::Quad(control, to), to, start, control, Last::Quad)
            }
            Shape::Arc' '(Step::Quad(control, to), to, start, to, Last::Quad)
            }
            Shape::Arc'
mutant line-ends-curve steps_are_absolute path.rt '(Step::Line(to), to, start, to, Last::Other)
            }
            Shape::Horizontal' '(Step::Line(to), to, start, self.control, self.last)
            }
            Shape::Horizontal'
mutant arc-nothing arcs_are_corrected_as_the_standard_says arc.rt 'if from == self.to {' 'if false {'
mutant arc-line arcs_are_corrected_as_the_standard_says arc.rt ' || rx == real(0.0) || ry == real(0.0) {' ' || rx == real(0.0) {'
mutant arc-sign arcs_are_corrected_as_the_standard_says arc.rt '(real(self.rx).abs(), real(self.ry).abs());
        if from' '(real(self.rx), real(self.ry));
        if from'
mutant arc-grows arcs_are_corrected_as_the_standard_says arc.rt 'if h > one { (grown(thin_x), grown(thin_y), one) }' 'if h > one { (rx, ry, one) }'
mutant arc-direction arcs_keep_their_shape_at_any_size arc.rt 'let (u, v) = (u / most, v / most);
        let size = (u * u + v * v).sqrt();' 'let size = (u * u + v * v).sqrt() / most;
        let (u, v) = (u / most, v / most);'
mutant arc-near arcs_keep_their_shape_at_any_size arc.rt 'real(held(x / reach / thin_x))' 'real(held(x * x / (reach * reach) / thin_x))'
mutant arc-reach arcs_keep_their_shape_at_any_size arc.rt 'let h = reach / longest * rest * most * size;' 'let h = (reach * reach).sqrt() / longest * rest * most * size;'
mutant arc-far arcs_keep_their_shape_at_any_size arc.rt 'if farthest > real(1e300) { (two, one) }' 'if false { (two, one) }'
mutant arc-flat extreme_arcs_stay_finite arc.rt 'if h < real(1e-15) && !self.is_large {' 'if false {'
mutant arc-short-way arcs_keep_their_shape_at_any_size arc.rt 'if h < real(1e-15) && !self.is_large {' 'if h < real(1e-15) {'
mutant arc-center arcs_become_curves arc.rt 'if self.is_large == self.is_sweep {' 'if self.is_large != self.is_sweep {'
mutant arc-large arcs_become_curves arc.rt 'if self.is_large { two * real(PI) - short } else { short }' 'short'
mutant arc-sweep arcs_become_curves arc.rt 'if self.is_sweep { turn } else { -turn }' 'turn'
mutant arc-rotation curves_lie_on_the_ellipse arc.rt 'held(c * a - s * b)' 'held(c * a + s * b)'
mutant arc-pull curves_lie_on_the_ellipse arc.rt 'real(4.0) / real(3.0)' 'real(3.0) / real(3.0)'
mutant arc-parts curves_lie_on_the_ellipse arc.rt '} else if turn <= quarter * real(2.0) {' '} else if turn <= quarter * real(2.5) {'
mutant ellipse-nothing an_arc_has_its_ellipse arc.rt 'if from == self.to || rx' 'if rx'
mutant ellipse-radii an_arc_has_its_ellipse arc.rt 'let radii = Point::new(held(rx), held(ry));' 'let radii = Point::new(self.rx, self.ry);'
mutant ellipse-center an_arc_has_its_ellipse arc.rt 'center: middle.moved(circle.way(cu, cv))' 'center: middle'
mutant ellipse-middle an_arc_has_its_ellipse arc.rt 'center: middle.moved(circle.way(cu, cv))' 'center: circle.way(cu, cv)'
mutant ellipse-start an_arc_has_its_ellipse arc.rt 'held(h * v - cv).atan2(held(h * u - cu))' 'held(h * v - cv).atan2(held(h * u + cu))'
mutant ellipse-rotation an_arc_has_its_ellipse arc.rt 'radii, rotation: self.rotation, start' 'radii, rotation: 0.0, start'
mutant ellipse-at an_arc_has_its_ellipse arc.rt 'self.center.moved(self.way(real(c), real(s)))' 'self.center.moved(self.way(real(s), real(c)))'
mutant ellipse-degrees an_arc_has_its_ellipse arc.rt 'held(real(radians) * real(180.0) / real(PI))' 'held(real(radians) * real(200.0) / real(PI))'
mutant mapped-mirror arcs_are_mapped arc.rt 'if area < zero { !self.is_sweep }' 'if false { !self.is_sweep }'
mutant mapped-short arcs_are_mapped arc.rt 'area.abs() * x * y / long' 'area.abs() * x * y'
mutant mapped-rotation arcs_are_mapped arc.rt 'real(90.0) / real(PI)' 'real(180.0) / real(PI)'
mutant mapped-moved mapped_arcs_are_simple_where_they_can_be arc.rt 'if a == 1.0 && b == 0.0 && c == 0.0 && d == 1.0 {' 'if false {'
mutant mapped-flat mapped_arcs_are_simple_where_they_can_be arc.rt 'if area == zero {' 'if false {'
mutant mapped-circle mapped_arcs_are_simple_where_they_can_be arc.rt 'if apart <= mean * real(1e-14) { zero }' 'if false { zero }'
mutant write-first a_path_begins_with_a_move write.rt 'if self.text.len() == 0 && !is_move {' 'if false {'
mutant write-refused a_path_begins_with_a_move write.rt '            return Err(WriteError);' '            self.text.push('"'"' '"'"');
            return Err(WriteError);'
mutant write-relative paths_are_written write.rt 'if is_relative { letter.to_ascii_lowercase() } else { letter }' 'letter'
mutant write-space paths_are_written write.rt 'if !is_first && !digits.as_str().starts_with('"'"'-'"'"') {' 'if false {'
mutant write-minus paths_are_written write.rt ' && !digits.as_str().starts_with('"'"'-'"'"')' ''
mutant write-exponent paths_are_written write.rt 'size < 0.00001 || size >= 1000000000000000.0' 'false'
mutant write-flags what_is_written_reads_back_the_same write.rt 'if arc.is_sweep() { " 1" } else { " 0" }' 'if arc.is_large() { " 1" } else { " 0" }'
mutant time-spaces time_grows_with_the_text scan.rt '    let mut end = whole;
' '    let mut end = whole;
    for k in 0..at {
        if k < b.len() && b[k] == b'"'"'~'"'"' {
            return None;
        }
    }
'

[ ${#names[@]} -gt 0 ] || { echo "error: no defect has such a name" >&2; exit 1; }
status=0
(cd "$work" && "$root/tools/bazel.sh" test --keep_going --jobs="${JOBS:-4}" --test_output=errors //...) > "$work/build.log" 2>&1 || status=$?
(cd "$work" && "$root/tools/bazel.sh" shutdown)
log_of() { echo "$work/bazel-testlogs/$1/squiggle_test/test.log"; }

# Bazel's status is 3 when only tests fail.
[ "$status" = 3 ] || { echo "error: the build ended with $status: see $work/build.log" >&2; exit 1; }
grep -E '^//unbroken:squiggle_test .*PASSED' "$work/build.log" > /dev/null ||
  { echo "error: the tests do not pass on the code as it is: see $work/build.log" >&2; exit 1; }

missed=0
for i in "${!names[@]}"; do
  name=${names[i]}
  finder=${finders[i]}
  if grep -E "$finder.*(FAILED|failed)|(FAILED|failed).*$finder" "$(log_of "$name")" > /dev/null; then
    echo "found   $name: the test $finder fails"
  else
    echo "MISSED  $name: the test $finder does not fail: see $(log_of "$name")"
    missed=1
  fi
done
[ $missed = 0 ] || exit 1
echo "every defect was found: ${#names[@]}"
