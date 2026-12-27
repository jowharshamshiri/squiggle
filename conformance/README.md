# Conformance

`run.sh` reads every `d`, `points`, `transform`, `viewBox` and `preserveAspectRatio` in the published cases of this folder and compares each with its line in `expected.txt`, writes all path data and reads it again, and times squiggle on 14 kinds of texts that make work grow. It needs an installed Rattle toolchain 0.27.376.

| Folder | From | Licence |
|---|---|---|
| `wpt/` | https://github.com/web-platform-tests/wpt at `6b199f22bf686136202e5c769181b37d5eff4fea`: of `svg/`, the pages on reading path data and points | 3-Clause BSD, in `LICENSE.md` |
| `wpt/import/` | The same repository and commit: the W3C's SVG 1.1 Second Edition Test Suite, of which the files on path data, polygons, polylines, transforms and `viewBox`. They are unchanged and keep the W3C's notices: Copyright 2008 or 2009 World Wide Web Consortium | The W3C offers its test suites [under two licences](https://www.w3.org/copyright/test-suites-licenses/). Used here is its 3-clause BSD License, in `import/LICENSE-W3C.md` |
| `resvg/` | https://github.com/linebender/resvg at `41e156d176b75d011ee501fadce87c985097aa38`: of its test files, those on paths, polygons, polylines, `transform` and `preserveAspectRatio` | Apache-2.0, in `LICENSE-APACHE` |

The cases are pages and pictures for a browser. What is taken from them are the texts of their attributes. **`expected.txt` is not from there:** a second reader, written from the standard's grammar with regular expressions, made it, and where a page says what a text means, that was compared by eye. So this tests the reading of texts, and is no claim to pass either test suite.
`!` is a mistake, `!odd` the last number of `points` without a partner.

`SHA256SUMS` pins each file. None of this folder is part of the can. `bazel-bin/conformance results FILE` writes what squiggle makes of each line of a file, a language, a tab and a text, to compare it with another reader.
