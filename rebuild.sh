#!/bin/bash
set -e

echo "Generating Xcode project..."
xcodegen generate

echo "Building Remote Conductor..."
xcodebuild -scheme Conductor -destination 'platform=macOS' build \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO 2>&1 | tail -5

echo "Build complete."
