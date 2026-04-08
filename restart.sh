#!/bin/bash
APP_PATH=$(find ~/Library/Developer/Xcode/DerivedData -path "*/Conductor-*/Build/Products/Debug/Remote Conductor.app" -maxdepth 5 2>/dev/null | head -1)

if [ -z "$APP_PATH" ]; then
    echo "Remote Conductor.app not found in DerivedData. Build it first."
    exit 1
fi

pgrep -x "Remote Conductor" >/dev/null && pkill -x "Remote Conductor"
sleep 1
open "$APP_PATH"
