"""Maakt Info.plist, pictogrammen, startbeeld en rechten van een app-map."""
import json, pathlib, plistlib, re, shutil, subprocess, sys
app, bundel, werk = map(pathlib.Path, sys.argv[1:4])

def fout(t):
    sys.exit("BOUWFOUT: " + t)
try:
    c = json.loads((app / "app.json").read_text())
except Exception as e:
    fout(f"app.json is niet leesbaar: {e}")
naam, bid = c.get("naam"), c.get("bundleId", "")
if not naam: fout("app.json heeft geen naam")
if not re.fullmatch(r"[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+", bid): fout("bundleId is ongeldig")
kleur = c.get("startkleur", "#000000")
if not re.fullmatch(r"#[0-9A-Fa-f]{6}", kleur): fout("startkleur moet er zo uitzien: #1A2B3C")
versie = str(c.get("versie", 1))
staand = ["UIInterfaceOrientationPortrait", "UIInterfaceOrientationPortraitUpsideDown"]
liggend = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
stand = {"staand": staand, "liggend": liggend, "beide": staand + liggend}.get(c.get("stand", "beide"))
if not stand: fout("stand moet staand, liggend of beide zijn")

p = {
    "CFBundleName": naam, "CFBundleDisplayName": naam, "CFBundleIdentifier": bid, "CFBundleExecutable": "App",
    "CFBundlePackageType": "APPL", "CFBundleInfoDictionaryVersion": "6.0", "CFBundleDevelopmentRegion": "nl",
    "CFBundleShortVersionString": "1." + versie, "CFBundleVersion": versie, "CFBundleSupportedPlatforms": ["iPhoneOS"],
    "MinimumOSVersion": "8.0", "UIDeviceFamily": [2], "UIRequiredDeviceCapabilities": ["armv7"], "LSRequiresIPhoneOS": True,
    "DTPlatformName": "iphoneos", "DTSDKName": "iphoneos9.3", "UISupportedInterfaceOrientations": stand,
    "UISupportedInterfaceOrientations~ipad": stand, "UIViewControllerBasedStatusBarAppearance": True,
    "CFBundleIcons~ipad": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["Icon-29", "Icon-40", "Icon-76"]}},
    "CFBundleIcons": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["Icon-29", "Icon-40", "Icon-76"]}},
    "UILaunchImageFile": "Start",
}
p.update(c.get("infoPlist", {}))
(bundel / "Info.plist").write_bytes(plistlib.dumps(p, fmt=plistlib.FMT_BINARY))
(bundel / "PkgInfo").write_text("APPL????")

if (app / "res").is_dir():
    for f in (app / "res").iterdir():
        if f.name in ("App", "Info.plist", "PkgInfo"): fout(f"res/{f.name} mag niet zo heten")
        (shutil.copytree if f.is_dir() else shutil.copy)(f, bundel / f.name)

svg = app / "icoon.svg"
if not svg.exists(): fout("icoon.svg ontbreekt")
def png(bron, uit, b, h):
    r = subprocess.run(["rsvg-convert", "-w", str(b), "-h", str(h), "-o", str(uit), str(bron)], capture_output=True, text=True)
    if r.returncode: fout(f"{bron.name} is geen geldige SVG: {r.stderr.strip()}")
for n in (29, 40, 76):
    png(svg, bundel / f"Icon-{n}.png", n, n); png(svg, bundel / f"Icon-{n}@2x.png", 2 * n, 2 * n)
effen = werk / "start.svg"
for n, b, h in (("Portrait", 768, 1024), ("Landscape", 1024, 768)):
    effen.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{b}" height="{h}"><rect width="{b}" height="{h}" fill="{kleur}"/></svg>')
    png(effen, bundel / f"Start-{n}~ipad.png", b, h)

shutil.copy("/etc/ssl/certs/ca-certificates.crt", bundel / "cacert.pem")
rechten = {"application-identifier": "XEIDRE8IPA." + bid, "keychain-access-groups": ["XEIDRE8IPA." + bid]}
rechten.update(c.get("rechten", {}))
(werk / "rechten.plist").write_bytes(plistlib.dumps(rechten))
