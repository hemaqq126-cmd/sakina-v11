#!/usr/bin/env python3
"""Add SAKINA's native side to the Android project that `flutter create` makes.

Run from the repository root after `flutter create`. It is idempotent: running
it twice changes nothing.
"""

import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PKG_DIR = os.path.join(ROOT, "android", "app", "src", "main", "kotlin", "com", "sakina", "sakina")
ASSETS_DIR = os.path.join(ROOT, "android", "app", "src", "main", "assets")
MANIFEST = os.path.join(ROOT, "android", "app", "src", "main", "AndroidManifest.xml")

NATIVE = [
    "MainActivity.kt",
    "AdhanAlarmReceiver.kt",
    "AdhanPlaybackService.kt",
    "BootReceiver.kt",
]

PERMISSIONS = [
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.USE_EXACT_ALARM",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    "android.permission.WAKE_LOCK",
    "android.permission.RECEIVE_BOOT_COMPLETED",
]

COMPONENTS = """
    <!-- SAKINA: adhan playback -->
    <receiver android:name=".AdhanAlarmReceiver" android:exported="false" />
    <receiver android:name=".BootReceiver" android:exported="true">
        <intent-filter>
            <action android:name="android.intent.action.BOOT_COMPLETED" />
            <action android:name="android.intent.action.QUICKBOOT_POWERON" />
            <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
        </intent-filter>
    </receiver>
    <service
        android:name=".AdhanPlaybackService"
        android:exported="false"
        android:foregroundServiceType="mediaPlayback" />
"""


def fail(msg):
    print("patch_android: " + msg, file=sys.stderr)
    sys.exit(1)


def copy_native():
    if not os.path.isdir(PKG_DIR):
        os.makedirs(PKG_DIR, exist_ok=True)
    for name in NATIVE:
        src = os.path.join(ROOT, "ci", "native", name)
        if not os.path.isfile(src):
            fail("missing " + src)
        shutil.copyfile(src, os.path.join(PKG_DIR, name))
    # flutter create may have produced a Java activity; the Kotlin one wins.
    for stale in ("MainActivity.java",):
        p = os.path.join(PKG_DIR, stale)
        if os.path.isfile(p):
            os.remove(p)


def copy_audio():
    os.makedirs(ASSETS_DIR, exist_ok=True)
    src = os.path.join(ROOT, "ci", "assets", "adhan.ogg")
    if not os.path.isfile(src):
        fail("missing " + src)
    shutil.copyfile(src, os.path.join(ASSETS_DIR, "adhan.ogg"))


def patch_manifest():
    if not os.path.isfile(MANIFEST):
        fail("missing " + MANIFEST)
    with open(MANIFEST, "r", encoding="utf-8") as f:
        xml = f.read()

    if "AdhanPlaybackService" in xml:
        print("patch_android: manifest already patched")
        return

    perms = "".join(
        '    <uses-permission android:name="%s" />\n' % p
        for p in PERMISSIONS
        if 'android:name="%s"' % p not in xml
    )
    marker = "<application"
    idx = xml.find(marker)
    if idx < 0:
        fail("no <application> in AndroidManifest.xml")
    xml = xml[:idx] + perms + xml[idx:]

    close = "</application>"
    cidx = xml.rfind(close)
    if cidx < 0:
        fail("no </application> in AndroidManifest.xml")
    xml = xml[:cidx] + COMPONENTS + xml[cidx:]

    with open(MANIFEST, "w", encoding="utf-8") as f:
        f.write(xml)


def main():
    if not os.path.isdir(os.path.join(ROOT, "android")):
        fail("no android/ folder: run flutter create first")
    copy_native()
    copy_audio()
    patch_manifest()
    print("patch_android: native adhan + location + permissions applied")


if __name__ == "__main__":
    main()
