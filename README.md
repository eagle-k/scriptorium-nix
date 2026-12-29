# scriptorium-nix

A Nix development shell for working on [Scriptorium](https://github.com/fable-hub/Scriptorium), including on NixOS without nix-ld.

It provides .NET SDK 10, Node.js 24, Python 3.13 with uv, Erlang/OTP 27 with rebar3, and the Chromium build that Scriptorium's Playwright version expects. This is a personal project, not an official part of Scriptorium.

## Usage

You need Nix with flakes enabled, and [direnv](https://direnv.net/) (ideally with [nix-direnv](https://github.com/nix-community/nix-direnv)).

Clone Scriptorium inside this directory, where Git ignores it:

```bash
git clone https://github.com/fable-hub/Scriptorium
direnv allow
cd Scriptorium
./build.sh test
```

To run some of the tests, name a project and a runtime, for example `./build.sh test quill js` or `./build.sh test all py`. `./build.sh docs` builds the documentation site.

Without direnv, run `nix develop` in this directory.

## Worktrees

To work on several Scriptorium branches at once, create the worktrees in `worktrees/`, which Git ignores here. The shell applies to them without further setup. From the `Scriptorium` directory:

```bash
git worktree add ../worktrees/my-branch -b my-branch
cd ../worktrees/my-branch
dotnet tool restore
dotnet husky install
```

The last two commands set up the commit hook, which checks that commit messages follow Conventional Commits. `./build.sh` also runs them.

## Caches

The shell keeps two things in `~/.cache/scriptorium-nix`:

- `nuget-packages`: a NuGet cache separate from `~/.nuget/packages`. The .NET SDK 11 bundles a build of FSharp.Core 11.0.101 that differs from the one on nuget.org. Once another project has put it in the shared cache, restoring Scriptorium fails with `NU1403`.
- `playwright`: links to the browsers in the Nix store. `playwright install`, which `./build.sh` runs, hangs if it cannot write to the browser directory.

## Status

Only `x86_64-linux` is supported.

Tested on 2026-12-29 with Scriptorium [`2975f7c`](https://github.com/fable-hub/Scriptorium/commit/2975f7c8e4790eb30fc3e5753eaedf9e82cb0a84), with `/lib64` hidden so that nix-ld could not help. The tests passed on .NET, JavaScript, TypeScript, Python and BEAM, including the browser tests, and the documentation site was built. Tests with a visible browser window and the release commands were not tested.

`.github/workflows/test.yml` runs the same checks every week against Scriptorium's `main` branch, once this repository is on GitHub.

## Updating

After `nix flake update`, or when Scriptorium changes its dependencies, check that:

- `dotnet --version` works inside the Scriptorium clone. Its `global.json` selects the SDK version.
- The browser revisions in `flake.nix` match `node_modules/playwright-core/browsers.json`. They are pinned, so `nix flake update` does not change them.

`ci/test-scriptorium.sh versions` checks both. It makes its own clone, so run it in an empty directory.

## License

[MIT](LICENSE)
