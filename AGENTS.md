@./README.md

- The formula installs release binaries only; it never builds the server.
- Each `sha256` must come from the server release's `SHA256SUMS`, through
  `scripts/bump.sh`; never hash a download by hand.
- Never run `make test-service` or `brew services start rabbit-ears` on a
  machine that may already run a Rabbit Ears server: both use port 8477.
- `brew style` formats the shell scripts too; `brew style --fix` applies it.
- Workflows check out with `Homebrew/actions/setup-homebrew`, which places
  the repository as the tap; macOS runners run only on dispatch.
