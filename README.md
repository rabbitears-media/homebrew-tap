# Rabbit Ears Homebrew Tap
Homebrew formulae for Rabbit Ears, the self-hosted media server, on macOS
(Apple silicon) and Linux (x86-64 and ARM64).

------------------------------------------------------------------------
## Install
```sh
brew install rabbitears-media/tap/rabbit-ears
brew services start rabbit-ears
```

Then open `http://<host>:8477` from a browser on the server's own network to
create the admin account; setup is refused from anywhere else.
- The service keeps its database, caches and images in
  `$(brew --prefix)/var/rabbit-ears/` and logs to
  `$(brew --prefix)/var/log/rabbit-ears.log`.
- It sets `RABBIT_EARS_DB` to that database; a command such as `rabbit-ears
  reset-password` acts on the service's database only with the same variable.
- `rabbit-ears --help` lists the other settings. Set them for the service as
  `KEY=value` lines in `~/.homebrew/services/rabbit-ears.env`, then `brew
  services restart rabbit-ears`; the file survives upgrades.
- `ffmpeg` comes with it, from Homebrew.
- The service runs as the user who started it, from their login: a macOS
  LaunchAgent, or a systemd user unit on Linux. On a Linux machine with no one
  logged in, `loginctl enable-linger` keeps it running.
- On Linux, LAN discovery needs `avahi-utils` and `avahi-daemon` running.

------------------------------------------------------------------------
## How the formula is made
`Formula/rabbit-ears.rb` installs the binary of a server release: the
release's archive for the platform, pinned by its hash in the release's
`SHA256SUMS`. The macOS binary is signed with a Developer ID; Homebrew does not
quarantine what a formula downloads, so Gatekeeper does not stop it. It is not
built from source, which would need Go and Node and the web client's npm
dependencies, for a binary identical to the release's.

The Bump workflow checks for a new server release hourly, points the formula
at it, runs the tests and pushes the change to `main`. Each run re-enables the
workflow, since GitHub disables the schedule of a repository with no commits
for 60 days.

------------------------------------------------------------------------
## Developing
- `make lint` runs `brew style` and `brew audit --strict --online`.
- `make test` tests the bump script, fetches every platform's archive to
  check its hash, then installs the formula from this checkout and runs
  `brew test`, which starts the server on a free port with a
  throwaway database.
- `make clean` uninstalls it again.
- `make test-service` starts the service on port 8477; it runs only in CI.
- `make bump` points the formula at the latest server release.
- The make targets link this checkout in as the `rabbitears-media/tap` tap
  and trust it, since Homebrew installs only from trusted taps.
- CI runs on Linux for every push but the Bump workflow's, which runs the
  same tests itself. Run it on macOS from the Actions tab: CI,
  Run workflow, with "Test on macOS instead of Linux" checked.


------------------------------------------------------------------------
*End of README*
