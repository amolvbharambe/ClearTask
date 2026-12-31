#!/usr/bin/env bash
# Build script for ClearTask (native SwiftUI macOS Task Manager)
# Outputs SEPARATE architecture-stamped .app bundles and .dmg installers:
#   dist/ClearTask_v<VERSION>_Build<BUILD>_macOS_AppleSilicon.app + .dmg (arm64)
#   dist/ClearTask_v<VERSION>_Build<BUILD>_macOS_Intel.app + .dmg (x86_64)
#
# Usage:
#   bash build.sh                    # Builds both arm64 and x86_64 (.app + .dmg)
#   bash build.sh --arch arm64       # Builds Apple Silicon only
#   bash build.sh --arch x86_64      # Builds Intel only
#   bash build.sh --no-dmg           # Skips creating .dmg disk images

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
SOURCES_DIR="$PROJECT_DIR/Sources"
DIST_DIR="${CLEARTASK_DIST_DIR:-$PROJECT_DIR/dist}"
BUILD_TMP="$(mktemp -d "${TMPDIR:-/tmp}/cleartask_build.XXXXXX")"
trap 'rm -rf "$BUILD_TMP"' EXIT

ARCH_MODE="both"
MAKE_DMG=1

while [[ $# -gt 0 ]]; do
    case "$1" in
        --arch)
            ARCH_MODE="${2:-both}"
            shift 2
            ;;
        --no-dmg)
            MAKE_DMG=0
            shift
            ;;
        --help|-h)
            cat <<'EOF'
ClearTask Build Script

What it does:
  Compiles ClearTask natively using Apple's built-in swiftc compiler (no Xcode project
  or third-party packages required) and produces separate Apple Silicon (arm64) and
  Intel (x86_64) version-stamped .app bundles and .dmg installers in ./dist/.

Options:
  --arch arm64|x86_64|both   Pick target CPU architecture (default: both)
  --no-dmg                   Build .app bundles only, skip .dmg creation
  --help, -h                 Show this help message
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $1 (use --help for usage)" >&2
            exit 1
            ;;
    esac
done

# Verify required Apple Command Line Tools
if ! command -v swiftc >/dev/null 2>&1; then
    echo "Error: swiftc was not found. Install Apple Command Line Tools with: xcode-select --install" >&2
    exit 1
fi

SDK_PATH="$(xcrun --show-sdk-path --sdk macosx 2>/dev/null || true)"
if [[ -z "$SDK_PATH" || ! -d "$SDK_PATH" ]]; then
    echo "Error: macOS SDK not found. Run: xcode-select --install" >&2
    exit 1
fi

# Read single-source version & build number from Sources/AppInfo.swift
APP_NAME="ClearTask"
VERSION="$(sed -n 's/.*static let version = "\([^"]*\)".*/\1/p' "$SOURCES_DIR/AppInfo.swift" | head -n1)"
BUILD_NUM="$(sed -n 's/.*static let buildNumber = \([0-9][0-9]*\).*/\1/p' "$SOURCES_DIR/AppInfo.swift" | head -n1)"

if [[ -z "$VERSION" || -z "$BUILD_NUM" ]]; then
    echo "Error: Could not read version/buildNumber from Sources/AppInfo.swift" >&2
    exit 1
fi

echo "==> Building $APP_NAME v${VERSION} (Build ${BUILD_NUM})"
mkdir -p "$DIST_DIR"

# Generate crisp vector AppIcon.icns once using AppKit (zero external assets needed)
ICON_ICNS="$BUILD_TMP/AppIcon.icns"
if command -v swift >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
    ICONSET_DIR="$BUILD_TMP/AppIcon.iconset"
    mkdir -p "$ICONSET_DIR"
    cat > "$BUILD_TMP/make_icon.swift" <<'SWIFT_EOF'
import AppKit
import Foundation

let outDir = CommandLine.arguments[1]

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )
    guard let bitmap = rep, let ctx = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let rect = NSRect(x: 0, y: 0, width: s, height: s)
    let pad = s * 0.08
    let card = rect.insetBy(dx: pad, dy: pad)
    let radius = s * 0.22
    let path = NSBezierPath(roundedRect: card, xRadius: radius, yRadius: radius)

    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.09, green: 0.45, blue: 0.94, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.06, green: 0.72, blue: 0.68, alpha: 1.0)
    )
    gradient?.draw(in: path, angle: -45)

    // Subtle inner highlight border
    NSColor.white.withAlphaComponent(0.24).setStroke()
    path.lineWidth = max(1, s * 0.018)
    path.stroke()

    // Crisp pulse waveform line
    let wave = NSBezierPath()
    let left = card.minX + card.width * 0.14
    let midY = card.midY
    let w = card.width * 0.72
    let h = card.height * 0.30
    wave.move(to: NSPoint(x: left, y: midY))
    wave.line(to: NSPoint(x: left + w * 0.22, y: midY))
    wave.line(to: NSPoint(x: left + w * 0.33, y: midY + h * 0.85))
    wave.line(to: NSPoint(x: left + w * 0.47, y: midY - h * 0.82))
    wave.line(to: NSPoint(x: left + w * 0.61, y: midY + h * 0.45))
    wave.line(to: NSPoint(x: left + w * 0.72, y: midY))
    wave.line(to: NSPoint(x: left + w, y: midY))
    wave.lineCapStyle = .round
    wave.lineJoinStyle = .round
    wave.lineWidth = max(2, s * 0.068)
    NSColor.white.setStroke()
    wave.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    if let data = renderIcon(size: px) {
        try? data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(name))
    }
}
SWIFT_EOF
    if swift "$BUILD_TMP/make_icon.swift" "$ICONSET_DIR" && iconutil -c icns "$ICONSET_DIR" -o "$ICON_ICNS"; then
        echo "  ✓ Generated vector AppIcon.icns"
    else
        echo "  ! Warning: Could not generate AppIcon.icns; continuing without custom icon."
        ICON_ICNS=""
    fi
else
    echo "  ! Warning: swift/iconutil unavailable; continuing without custom icon."
    ICON_ICNS=""
fi

SWIFT_FILES=()
while IFS= read -r file; do
    SWIFT_FILES+=("$file")
done < <(find "$SOURCES_DIR" -maxdepth 1 -name '*.swift' | sort)

if [[ ${#SWIFT_FILES[@]} -eq 0 ]]; then
    echo "Error: No .swift files found in $SOURCES_DIR" >&2
    exit 1
fi

build_arch() {
    local arch="$1"
    local arch_tag="$2"
    local target="${arch}-apple-macos13.0"
    local stamp_name="${APP_NAME}_v${VERSION}_Build${BUILD_NUM}_macOS_${arch_tag}"
    local app_dir="$DIST_DIR/${stamp_name}.app"
    local contents_dir="$app_dir/Contents"
    local macos_dir="$contents_dir/MacOS"
    local res_dir="$contents_dir/Resources"

    echo ""
    echo "==> Compiling ${stamp_name}.app ($target)..."
    rm -rf "$app_dir"
    mkdir -p "$macos_dir" "$res_dir"

    swiftc \
        -swift-version 5 \
        -O \
        -sdk "$SDK_PATH" \
        -target "$target" \
        -framework AppKit \
        -framework SwiftUI \
        -framework Combine \
        -framework IOKit \
        -framework Network \
        -framework ServiceManagement \
        -framework UserNotifications \
        -o "$macos_dir/$APP_NAME" \
        "${SWIFT_FILES[@]}"

    chmod +x "$macos_dir/$APP_NAME"

    sed \
        -e "s/__VERSION__/${VERSION}/g" \
        -e "s/__BUILD__/${BUILD_NUM}/g" \
        -e "s/__ARCH_LABEL__/${arch_tag} (${arch})/g" \
        "$SOURCES_DIR/Info.plist.template" > "$contents_dir/Info.plist"

    if [[ -n "$ICON_ICNS" && -f "$ICON_ICNS" ]]; then
        cp "$ICON_ICNS" "$res_dir/AppIcon.icns"
    fi

    if command -v codesign >/dev/null 2>&1; then
        codesign --force --deep --sign - "$app_dir"
    fi

    if command -v lipo >/dev/null 2>&1; then
        echo "  ✓ Binary arch check: $(lipo -archs "$macos_dir/$APP_NAME")"
    fi
    echo "  ✓ Built: $app_dir"

    if [[ "$MAKE_DMG" -eq 1 ]]; then
        local dmg_stage="$BUILD_TMP/dmg_${arch_tag}"
        local dmg_out="$DIST_DIR/${stamp_name}.dmg"
        rm -rf "$dmg_stage" "$dmg_out"
        mkdir -p "$dmg_stage"
        if command -v ditto >/dev/null 2>&1; then
            ditto "$app_dir" "$dmg_stage/$(basename "$app_dir")"
        else
            cp -R "$app_dir" "$dmg_stage/"
        fi
        ln -s /Applications "$dmg_stage/Applications"
        local vol_name="${APP_NAME} v${VERSION} (${arch_tag})"
        local diskutil_help=""
        local has_diskutil_from=0
        if command -v diskutil >/dev/null 2>&1; then
            if diskutil_help="$(diskutil help image create from 2>&1)"; then
                has_diskutil_from=1
            else
                diskutil_help=""
            fi
        fi
        if [[ "$diskutil_help" == *"--volumeName"* ]]; then
            local dmg_log="$BUILD_TMP/diskutil_${arch_tag}.log"
            if ! diskutil image create from \
                --format UDZO \
                --volumeName "$vol_name" \
                "$dmg_stage" \
                "$dmg_out" >"$dmg_log" 2>&1; then
                echo "Error: diskutil image create from failed:" >&2
                cat "$dmg_log" >&2
                exit 1
            fi
        elif command -v hdiutil >/dev/null 2>&1; then
            hdiutil create \
                -volname "$vol_name" \
                -srcfolder "$dmg_stage" \
                -ov \
                -format UDZO \
                "$dmg_out" </dev/null >/dev/null
        elif [[ "$has_diskutil_from" -eq 1 ]]; then
            local dmg_log="$BUILD_TMP/diskutil_${arch_tag}.log"
            if ! diskutil image create from \
                --format UDZO \
                "$dmg_stage" \
                "$dmg_out" >"$dmg_log" 2>&1; then
                echo "Error: diskutil image create from failed:" >&2
                cat "$dmg_log" >&2
                exit 1
            fi
        else
            echo "Error: Neither 'diskutil image create from' nor 'hdiutil' is available to create DMGs." >&2
            exit 1
        fi
        echo "  ✓ Packaged DMG: $dmg_out"
    fi
}

case "$ARCH_MODE" in
    arm64)
        build_arch "arm64" "AppleSilicon"
        ;;
    x86_64)
        build_arch "x86_64" "Intel"
        ;;
    both)
        build_arch "arm64" "AppleSilicon"
        build_arch "x86_64" "Intel"
        ;;
    *)
        echo "Error: Invalid --arch value '$ARCH_MODE'. Use arm64, x86_64, or both." >&2
        exit 1
        ;;
esac

if [[ "$MAKE_DMG" -eq 1 ]] && command -v shasum >/dev/null 2>&1; then
    if compgen -G "$DIST_DIR/${APP_NAME}_v${VERSION}_Build${BUILD_NUM}_macOS_*.dmg" >/dev/null; then
        (cd "$DIST_DIR" && shasum -a 256 "${APP_NAME}_v${VERSION}_Build${BUILD_NUM}_macOS_"*.dmg > "SHA256SUMS_v${VERSION}_Build${BUILD_NUM}.txt")
        echo "  ✓ Generated: $DIST_DIR/SHA256SUMS_v${VERSION}_Build${BUILD_NUM}.txt"
    fi
fi

# Generate machine-readable Release Manifest JSON
if command -v python3 >/dev/null 2>&1; then
    MANIFEST_OUT="$DIST_DIR/release_manifest_v${VERSION}_Build${BUILD_NUM}.json"
    python3 - "$MANIFEST_OUT" "$APP_NAME" "$VERSION" "$BUILD_NUM" "$DIST_DIR" "$ARCH_MODE" <<'PYEOF'
import hashlib, json, os, sys
from datetime import datetime, timezone

out_path, app_name, version, build_num, dist_dir, arch_mode = sys.argv[1:7]
prefix = f"{app_name}_v{version}_Build{build_num}_macOS_"

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()

artifacts = []
if os.path.isdir(dist_dir):
    for name in sorted(os.listdir(dist_dir)):
        if name.startswith(prefix) and name.endswith(".dmg"):
            full = os.path.join(dist_dir, name)
            artifacts.append({
                "filename": name,
                "bytes": os.path.getsize(full),
                "sha256": sha256_file(full)
            })

archs = ["arm64", "x86_64"] if arch_mode == "both" else [arch_mode]
manifest = {
    "schemaVersion": 1,
    "appName": app_name,
    "version": version,
    "build": int(build_num),
    "generatedAtUTC": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "minimumMacOS": "13.0",
    "architectures": archs,
    "codeSigning": "ad-hoc",
    "notarized": False,
    "offlineOnly": True,
    "testCommand": "bash Tests/run_tests.sh",
    "artifacts": artifacts
}

with open(out_path, "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=2)
PYEOF
    echo "  ✓ Generated: $MANIFEST_OUT"
fi

echo ""
echo "Done! Outputs saved in: $DIST_DIR"
ls -lh "$DIST_DIR"
