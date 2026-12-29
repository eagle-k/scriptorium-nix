#!/usr/bin/env bash
# Clone the latest Scriptorium into ./Scriptorium and run one of its test suites.
# Run it inside the development shell: ci/test-scriptorium.sh <target>
set -euo pipefail

target=$1

git clone --quiet --depth 1 https://github.com/fable-hub/Scriptorium Scriptorium
cd Scriptorium
echo "Scriptorium revision: $(git rev-parse HEAD)"

case $target in
    versions)
        # Fails if global.json asks for an SDK that the shell does not have.
        dotnet --version

        npm ci --ignore-scripts --no-audit --no-fund
        status=0
        for name in chromium chromium-headless-shell ffmpeg; do
            revision=$(node -p "require('./node_modules/playwright-core/browsers.json').browsers.find(b => b.name === '$name').revision")
            directory=${name//-/_}-$revision
            if [ -e "$PLAYWRIGHT_BROWSERS_PATH/$directory" ]; then
                echo "$directory: in the shell"
            else
                echo "$directory: needed by Playwright, but not in the shell"
                status=1
            fi
        done
        exit $status
        ;;
    docs)
        ./build.sh docs
        ;;
    *)
        ./build.sh test all "$target"
        ;;
esac
