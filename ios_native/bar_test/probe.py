"""Starts the probe in every way and with different Info.plist entries. Pictures are measured, not kept."""
import os, pathlib, plistlib, subprocess, time

def sh(*a, **k):
    r = subprocess.run(a, capture_output=True, text=True, **k)
    if r.returncode:
        print("FAILED", a[:4], (r.stderr or r.stdout)[-600:])
    return r.stdout.strip()

sim = lambda *a, **k: sh("xcrun", "simctl", *a, **k)

def ink_at_top():
    """How many pixels in the top strip are not the plain background."""
    sim("io", "booted", "screenshot", "/tmp/p.png")
    sh("sips", "-s", "format", "bmp", "/tmp/p.png", "--out", "/tmp/p.bmp")
    d = open("/tmp/p.bmp", "rb").read()
    off, w, h, bpp = int.from_bytes(d[10:14], "little"), int.from_bytes(d[18:22], "little"), int.from_bytes(d[22:26], "little", signed=True), int.from_bytes(d[28:30], "little") // 8
    row = (w * bpp + 3) // 4 * 4
    def line(y):
        k = y if h < 0 else abs(h) - 1 - y
        return d[off + k * row: off + k * row + w * bpp]
    mid = line(abs(h) // 2)[w // 2 * bpp: w // 2 * bpp + 3]
    n = 0
    for y in range(4, 64, 3):
        l = line(y)
        for x in range(w // 25, w - w // 25, 2):
            p = l[x * bpp: x * bpp + 3]
            if any(abs(a - b) > 40 for a, b in zip(p, mid)):
                n += 1
    return n

base = dict(CFBundleExecutable="Probe", CFBundleName="Probe", CFBundleVersion="1", CFBundleShortVersionString="1.0", CFBundlePackageType="APPL",
    MinimumOSVersion="16.0", UIDeviceFamily=[1, 2], UILaunchScreen={}, UIRequiresFullScreen=False, UIStatusBarHidden=False, UIViewControllerBasedStatusBarAppearance=True,
    UISupportedInterfaceOrientations=["UIInterfaceOrientation" + o for o in ("Portrait", "PortraitUpsideDown", "LandscapeLeft", "LandscapeRight")])
plists = {
    "now": {},
    "requires_full": dict(UIRequiresFullScreen=True),
    "plist_hidden": dict(UIStatusBarHidden=True),
    "compat": dict(UIDesignRequiresCompatibility=True),
    "scenes": dict(UIApplicationSceneManifest=dict(UIApplicationSupportsMultipleScenes=False)),
}
print('PROBE settings', sim('spawn', 'booted', 'defaults', 'read', 'com.apple.springboard')[:1500].replace(chr(10), ' '))
runs = [("now", w) for w in ("swiftui_vc", "swiftui_mod", "swiftui_overlays", "uikit")] + [(p, "swiftui_mod") for p in plists if p != "now"] + [("requires_full", "swiftui_vc")]
for plist, way in runs:
    bid = "com.drawvec.probe." + plist.replace("_", "-")
    app = pathlib.Path("probe_apps") / (plist + ".app")
    app.mkdir(parents=True, exist_ok=True)
    sh("cp", "Probe", str(app / "Probe"))
    (app / "Info.plist").write_bytes(plistlib.dumps({**base, **plists[plist], "CFBundleIdentifier": bid}))
    sim("install", "booted", str(app))
    sim("launch", "booted", bid, env={**os.environ, "SIMCTL_CHILD_WAY": way})
    log = pathlib.Path(sim("get_app_container", "booted", bid, "data")) / "Documents/log.txt"
    log.unlink(missing_ok=True)
    # Steps at 2 s + 4 s each: hidden, shown, hidden, shown
    got, inks, last = 0, [], -1
    end = time.time() + 45
    time.sleep(3)
    while time.time() < end and got < 4:
        ink = ink_at_top()
        n = len(log.read_text().splitlines()) if log.exists() else 0
        if n > got:
            got = n
            inks.append(last)
        last = ink
        time.sleep(0.3)
    print("PROBE", plist, way, "ink:", inks)
    for l in (log.read_text().splitlines() if log.exists() else ["no log"]):
        print("PROBE    ", l)
    sim("terminate", "booted", bid)
