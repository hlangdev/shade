# Security

Only supported branch is `main`. There is no security bounty.

Report a vulnerability in the terminal emulator (`src/*.hln`, including escape-sequence parsing, PTY/process handling, config loading, and display/rendering paths) or installer (`scripts/install.sh`) through [GitHub private vulnerability reporting](https://github.com/hlangdev/shade/security/advisories/new). Do not open a public issue for a vulnerability.

External dependencies (`h-lang` and `hllibs/hlwin`) follow their upstream security advisories.

A crash, rendering artifact, or build failure on non-sensitive input is a normal bug. Use a public issue for that.
