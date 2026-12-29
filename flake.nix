{
  description = "Development shell for Scriptorium";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      dotnet = pkgs.dotnetCorePackages.sdk_10_0-bin;

      # Same OTP major version as CI.
      beam = pkgs.beam.packages.erlang_27;

      # The Chromium that Playwright downloads does not start on NixOS without
      # nix-ld. Playwright only looks for the exact revisions that belong to its
      # own version, so take those builds and patch them the way nixpkgs does.
      # Keep these in sync with the Playwright version in Scriptorium's
      # package-lock.json (see browsers.json in playwright-core).
      chromiumRevision = "1223";
      chromiumVersion = "148.0.7778.96";
      ffmpegRevision = "1011";
      fetchChromium = name: hash: pkgs.fetchzip {
        url = "https://cdn.playwright.dev/builds/cft/${chromiumVersion}/linux64/${name}.zip";
        inherit hash;
      };
      # Playwright downloads a browser again unless it has this marker.
      markInstalled = "touch $out/INSTALLATION_COMPLETE";
      components = pkgs.playwright-driver.components;

      # Without any fonts, text has no height in Chromium and pages can crash.
      fallbackFonts = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };

      playwrightBrowsers = pkgs.linkFarm "playwright-browsers" {
        "chromium-${chromiumRevision}" = components.chromium.overrideAttrs {
          src = fetchChromium "chrome-linux64"
            "sha256-TnplS4C/PPcmyWrMCqWh7c1KrpevHJFKO0gfh46M3tk=";
          postInstall = markInstalled;
        };
        "chromium_headless_shell-${chromiumRevision}" =
          components.chromium-headless-shell.overrideAttrs {
            src = fetchChromium "chrome-headless-shell-linux64"
              "sha256-BnWKlFsucXDW/Iz96WhOcaIF8TznkwDWFlm1CRFucVc=";
            buildPhase = ''
              mkdir -p $out
              cp -R . $out/chrome-headless-shell-linux64
              ${markInstalled}
            '';
          };
        "ffmpeg-${ffmpegRevision}" = pkgs.fetchzip {
          url = "https://cdn.playwright.dev/builds/ffmpeg/${ffmpegRevision}/ffmpeg-linux.zip";
          stripRoot = false;
          postFetch = markInstalled;
          hash = "sha256-E5ngRCdQSQnGcZn66x1wwYJV93PkY4aOXJlO0F4joHA=";
        };
      };
    in {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          dotnet
          pkgs.git

          # JavaScript / TypeScript, and the documentation site
          pkgs.nodejs_24

          # Python
          pkgs.python313
          pkgs.uv

          # Erlang/BEAM
          beam.erlang
          beam.rebar3
        ];

        DOTNET_ROOT = "${dotnet}/share/dotnet";

        # The Python builds that uv downloads do not start on NixOS without
        # nix-ld, so use the one from this shell.
        UV_PYTHON = pkgs.python313.interpreter;
        UV_PYTHON_DOWNLOADS = "never";

        # Do not remove browsers of other Playwright versions from the directory
        # that the hook below sets up.
        PLAYWRIGHT_SKIP_BROWSER_GC = "1";

        shellHook = ''
          scriptorium_cache="''${XDG_CACHE_HOME:-$HOME/.cache}/scriptorium-nix"

          # The .NET SDK bundles its own build of some FSharp.Core versions, and
          # NuGet caches it under the same version as the one on nuget.org. If
          # another project's SDK did that, restoring fails with NU1403 because
          # Scriptorium's lock files have the hash from nuget.org.
          export NUGET_PACKAGES="$scriptorium_cache/nuget-packages"

          # Scriptorium's build runs `playwright install chromium`, which needs to
          # lock the browser directory. It hangs if that is in the Nix store, so
          # link the browsers into a writable one.
          export PLAYWRIGHT_BROWSERS_PATH="$scriptorium_cache/playwright"
          mkdir -p "$PLAYWRIGHT_BROWSERS_PATH"
          ln -sfn ${playwrightBrowsers}/* "$PLAYWRIGHT_BROWSERS_PATH/"
          unset scriptorium_cache

          # Minimal containers, such as the one in CI, have no fonts. Leave the
          # configuration of other systems alone.
          if [ ! -e /etc/fonts/fonts.conf ] && [ -z "''${FONTCONFIG_FILE:-}" ]; then
            export FONTCONFIG_FILE=${fallbackFonts}
          fi
        '';
      };
    };
}
