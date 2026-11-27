#!/usr/bin/env bash
# Type-checks Tests/CompileFail/*.swift in Swift's -verify mode against TopBarKit.
# Each file must produce only the diagnostics declared in its `// expected-error` comments;
# notes originating in TopBarKit's own sources are ignored.
set -euo pipefail
cd "$(dirname "$0")/.."

# Keep in step with the platforms in Package.swift.
deployment_target="26.0"

swift build --target TopBarKit
bin_path="$(swift build --show-bin-path)"

status=0
for file in Tests/CompileFail/*.swift; do
    if xcrun swiftc -typecheck -swift-version 6 \
        -target "$(uname -m)-apple-macosx${deployment_target}" \
        -I "$bin_path" -I "$bin_path/Modules" \
        -Xfrontend -verify -Xfrontend -verify-ignore-unrelated \
        "$file"; then
        echo "ok    $file"
    else
        echo "FAIL  $file"
        status=1
    fi
done
exit "$status"
