#!/usr/bin/env python3
"""Makes a scratch copy of the app behave like an Android phone, for screenshots.

Usage: python3 -I patch_for_android.py <copy of app/>

The copy is only ever used to render screenshots; the repository is not touched.
It changes three things, all in lib/:

* Platform.isAndroid is true and every other Platform.isXxx is false, so the
  screens show the Android wording (notes, save location, hotspot).
* button text styles name Roboto (a TextStyle without a family is Android's
  default font on a phone, but flutter_test would draw it in its test font).
* findLanAddresses() reports a fixed home Wi-Fi address, 192.168.1.23.
* the session server listens on loopback (the screens still show 192.168.1.23),
  so the harness can act as a guest without a real network.
"""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1]) / "lib"

PLATFORM = {
    "isAndroid": "true",
    "isIOS": "false",
    "isMacOS": "false",
    "isWindows": "false",
    "isLinux": "false",
    "isFuchsia": "false",
}

for path in root.rglob("*.dart"):
    text = path.read_text()
    new = re.sub(r"\bPlatform\.(is[A-Za-z]+)\b",
                 lambda m: PLATFORM.get(m.group(1), m.group(0)), text)
    if new != text:
        path.write_text(new)

theme = root / "ui" / "theme.dart"
text = theme.read_text()
theme.write_text(text.replace("TextStyle(fontSize:", "TextStyle(fontFamily: 'Roboto', fontSize:"))

lan = root / "net" / "lan_address.dart"
text = lan.read_text()
text, n = re.subn(
    r"Future<List<LanAddress>> findLanAddresses\(\) async \{.*?\n\}\n",
    "Future<List<LanAddress>> findLanAddresses() async => [\n"
    "      LanAddress(InternetAddress('192.168.1.23'), 'wlan0', LanKind.wifi),\n"
    "    ];\n",
    text, flags=re.S)
assert n == 1, "findLanAddresses not found"
lan.write_text(text)

ctl = root / "session" / "session_controller.dart"
text = ctl.read_text()
old = "await server.start([for (final a in found) a.address]);"
assert old in text, "server.start call not found"
ctl.write_text(text.replace(old, "await server.start([InternetAddress.loopbackIPv4]);"))
print("patched", root)
