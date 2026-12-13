#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="$(mktemp -d)"
app="$out/Payload/WatchPDF.app"
mkdir -p "$app"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>ru.pdfonwatch.photos</string>
<key>CFBundleDisplayName</key><string>Watch PDF</string>
<key>CFBundleName</key><string>WatchPDF</string>
<key>CFBundleExecutable</key><string>WatchPDF</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>16.0</string>
<key>LSRequiresIPhoneOS</key><true/>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
<key>CFBundleDevelopmentRegion</key><string>ru</string>
<key>UILaunchScreen</key><dict/>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
<key>CFBundleIcons</key><dict><key>CFBundlePrimaryIcon</key><dict><key>CFBundleIconFiles</key><array><string>Icon60</string></array></dict></dict>
<key>NSPhotoLibraryAddUsageDescription</key><string>Сохранение выбранных страниц для просмотра на часах.</string>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string><string>UIInterfaceOrientationLandscapeRight</string><string>UIInterfaceOrientationLandscapeLeft</string></array>
<key>LSSupportsOpeningDocumentsInPlace</key><true/>
<key>CFBundleDocumentTypes</key><array><dict>
<key>CFBundleTypeName</key><string>PDF</string><key>CFBundleTypeRole</key><string>Viewer</string>
<key>LSHandlerRank</key><string>Alternate</string><key>LSItemContentTypes</key><array><string>com.adobe.pdf</string></array></dict></array>
</dict></plist>
PLIST
cat > "$out/icon.swift" <<'ICON'
import AppKit
let size=NSSize(width:1024,height:1024)
let image=NSImage(size:size)
image.lockFocus()
NSColor(red:0.11,green:0.07,blue:0.19,alpha:1).setFill()
NSBezierPath(rect:NSRect(origin:.zero,size:size)).fill()
func panel(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ color:NSColor) {
    color.setFill()
    NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:radius,yRadius:radius).fill()
}
let lavender=NSColor(red:0.75,green:0.65,blue:1,alpha:1)
let mint=NSColor(red:0.64,green:1,blue:0.82,alpha:1)
panel(328,76,368,872,90,lavender)
panel(166,184,692,656,188,lavender)
panel(214,232,596,560,147,NSColor(red:0.22,green:0.14,blue:0.36,alpha:1))
panel(320,606,384,54,27,mint)
panel(320,486,384,54,27,mint)
panel(320,366,230,54,27,mint)
image.unlockFocus()
let bitmap=NSBitmapImageRep(data:image.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
ICON
xcrun --sdk macosx swift "$out/icon.swift" "$out/icon.png"
for i in 2 3; do sips -Z "$((60*i))" "$out/icon.png" --out "$app/Icon60@${i}x.png" >/dev/null; done
xcrun --sdk iphoneos swiftc -parse-as-library -swift-version 5 -O -target arm64-apple-ios16.0 -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" -module-name WatchPDF -Xlinker -no_adhoc_codesign -o "$app/WatchPDF" Reader.swift
plutil -lint "$app/Info.plist"
file "$app/WatchPDF" | grep arm64
xcrun vtool -show-build "$app/WatchPDF" | grep 'platform IOS'
test -x "$app/WatchPDF"
target="$PWD/WatchPDF-iPhone-unsigned.ipa"
(cd "$out" && /usr/bin/zip -qr "$target" Payload)
unzip -t "$target"
shasum -a 256 WatchPDF-iPhone-unsigned.ipa > SHA256-iphone.txt
cat SHA256-iphone.txt