#!/usr/bin/env python3
"""Patch Flutter-generated Android shell with USBLadk USB-host implementation.
Idempotent. Run after 'flutter create --org com.usbladk ... .'.
"""
from pathlib import Path
import re
import shutil

root = Path(__file__).resolve().parent.parent
android = root / "android"
activity = android / "app/src/main/kotlin/com/usbladk/usbladk/MainActivity.kt"
build = android / "app/build.gradle.kts"
manifest = android / "app/src/main/AndroidManifest.xml"

for needed in (android, build, manifest):
    if not needed.exists():
        raise SystemExit(f"Missing {needed}. Run flutter create first.")

activity.parent.mkdir(parents=True, exist_ok=True)
shutil.copyfile(root / "native/android/MainActivity.kt", activity)

gradle = build.read_text()
dep = 'implementation("me.jahnen.libaums:core:0.10.0")'
if dep not in gradle:
    gradle += f"\n// USB Mass Storage OTG backend\ndependencies {{\n    {dep}\n}}\n"
    build.write_text(gradle)
xml = manifest.read_text()
feature = '<uses-feature android:name="android.hardware.usb.host" android:required="false" />'
if feature not in xml:
    xml = re.sub(r'(<manifest[^>]*>)', r'\1\n    ' + feature, xml, count=1)
    manifest.write_text(xml)
print("Android OTG backend configured.")
