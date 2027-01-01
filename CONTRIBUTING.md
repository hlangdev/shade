# Contributing to shade

This repository is `hlangdev/shade`.

## Build

You need `hlc` (the H compiler) and `hlpkg` to fetch `hlwin` from `hlangdev/hllibs` (pinned in `h.lock`).

```bash
make build
make test
```

`make build` compiles `build/shade`. `make test` runs `tests/shade_test.hln`, `tests/shade_core_bugs_test.hln`, and `tests/shade_render_bugs_test.hln`.

## License

All contributions to **shade** (`hlangdev/shade`) are submitted under the [BSD 3-Clause License](LICENSE). By opening a pull request, you confirm your changes are original work (or properly attributed permissive-licensed code) that you have the right to submit under the BSD 3-Clause License.

Keep dependencies strictly OSI-permissive (Apache-2.0, MIT, BSD-2/3-Clause, ISC, Zlib, Unlicense). Do not include GPL, AGPL, proprietary, or non-commercial code.

## Pull requests

All pull request commits must carry a GitHub-verified commit signature (SSH or GPG).

Build and test your changes locally before opening a pull request; untested AI-generated diffs will be closed.

Say what changed and which checks you ran. Keep the change to the files that task needs. Do not add personal names, home paths, or machine names. Email addresses are okay if you are comfortable with having them in the repo forever (otherwise use a noreply address).

Commit messages should say why the change was made, in a sentence or two.

Be nice and respectful.

## Development note

Coding assistants are used for parts of this project; changes are reviewed and tested by humans.
