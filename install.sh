#!/bin/bash
set -euo pipefail

APP_NAME="Claude Status Monitor"
BUNDLE_ID="com.ethanknox.claude-status-monitor"
INSTALL_DIR="$HOME/Applications"
APP_BUNDLE="$INSTALL_DIR/$APP_NAME.app"
LAUNCHD_PLIST="$HOME/Library/LaunchAgents/$BUNDLE_ID.plist"
LOG_FILE="$HOME/Library/Logs/claude-status-monitor.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

uninstall() {
    echo "Uninstalling $APP_NAME..."
    launchctl unload "$LAUNCHD_PLIST" 2>/dev/null || true
    rm -f "$LAUNCHD_PLIST"
    rm -rf "$APP_BUNDLE"
    echo "Uninstalled."
}

install() {
    echo "Installing $APP_NAME..."

    # Stop existing instance
    launchctl unload "$LAUNCHD_PLIST" 2>/dev/null || true

    # Create app bundle
    mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
    cp "$SCRIPT_DIR/.build/release/ClaudeStatusMonitor" "$APP_BUNDLE/Contents/MacOS/"
    cp "$SCRIPT_DIR/Info.plist" "$APP_BUNDLE/Contents/"
    cp "$SCRIPT_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/"
    cp "$SCRIPT_DIR/event.wav" "$APP_BUNDLE/Contents/Resources/"

    # Ad-hoc codesign so macOS grants notification permissions
    codesign --force --sign - "$APP_BUNDLE"

    # Create launchd plist
    mkdir -p "$HOME/Library/LaunchAgents"
    cat > "$LAUNCHD_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$BUNDLE_ID</string>
    <key>Program</key>
    <string>$APP_BUNDLE/Contents/MacOS/ClaudeStatusMonitor</string>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$LOG_FILE</string>
    <key>StandardErrorPath</key>
    <string>$LOG_FILE</string>
</dict>
</plist>
EOF

    # Start the agent
    launchctl load "$LAUNCHD_PLIST"

    echo ""
    echo "Installed and started $APP_NAME."
    echo "  App:    $APP_BUNDLE"
    echo "  Agent:  $LAUNCHD_PLIST"
    echo "  Logs:   $LOG_FILE"
    echo ""
    echo "Grant notification permission in System Settings > Notifications if prompted."
}

if [[ "${1:-}" == "--uninstall" ]]; then
    uninstall
else
    install
fi
