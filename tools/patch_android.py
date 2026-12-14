"""Edits the Android manifest that `flutter create` makes so AK Player:
- can use the internet and plain http:// IPTV streams
- installs on Fire TV / Google TV (no touchscreen needed)
- shows up on the TV home screen (LEANBACK launcher + banner)
Safe to run more than once.
"""
import os
import re
import shutil
import sys

PATH = "android/app/src/main/AndroidManifest.xml"

with open(PATH, encoding="utf-8") as f:
    xml = f.read()

features = [
    '<uses-permission android:name="android.permission.INTERNET"/>',
    '<uses-feature android:name="android.hardware.touchscreen" android:required="false"/>',
    '<uses-feature android:name="android.software.leanback" android:required="false"/>',
]
for line in features:
    if line not in xml:
        xml = xml.replace("<application", "    " + line + "\n    <application", 1)

if "usesCleartextTraffic" not in xml:
    xml = xml.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
if "android:banner" not in xml:
    xml = xml.replace("<application", '<application\n        android:banner="@mipmap/ic_launcher"', 1)

xml = xml.replace('android:label="ak_player"', 'android:label="AK Player"')

if "LEANBACK_LAUNCHER" not in xml:
    xml, n = re.subn(
        r'(<category android:name="android.intent.category.LAUNCHER"\s*/>)',
        r'\1\n                <category android:name="android.intent.category.LEANBACK_LAUNCHER"/>',
        xml,
        count=1,
    )
    if n == 0:
        sys.exit("Could not find the LAUNCHER category in the manifest")

with open(PATH, "w", encoding="utf-8") as f:
    f.write(xml)

print("Android manifest patched for AK Player")

# Use AK Player's fixed signing key, so every new APK installs over the old one.
here = os.path.dirname(os.path.abspath(__file__))
key = os.path.join(here, "debug.keystore")
if os.path.exists(key):
    dest_dir = os.path.join(os.path.expanduser("~"), ".android")
    os.makedirs(dest_dir, exist_ok=True)
    shutil.copyfile(key, os.path.join(dest_dir, "debug.keystore"))
    print("Using AK Player's fixed signing key")
