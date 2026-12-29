"""Switches full screen on and off in the running test app and takes a picture each time."""
import json, pathlib, socket, subprocess, sys, time

out, tag = pathlib.Path(sys.argv[1]), sys.argv[2]
sim = lambda *a: subprocess.run(["xcrun", "simctl", *a], capture_output=True, text=True, check=True).stdout.strip()
port_file = pathlib.Path(sim("get_app_container", "booted", "com.drawvec.bartest", "data")) / "Documents/.ios_bridge/rpc_port.txt"
for _ in range(60):
    if port_file.exists():
        break
    time.sleep(0.5)
port = int(port_file.read_text())


def ask(**req):
    with socket.create_connection(("127.0.0.1", port), timeout=10) as s:
        s.sendall((json.dumps(req) + "\n").encode())
        data = b""
        while not data.endswith(b"\n"):
            more = s.recv(4096)
            if not more:
                break
            data += more
    return json.loads(data)


time.sleep(4)
ask(cmd="get_status_bar_hidden")
time.sleep(0.5)
print(tag, "start", ask(cmd="get_status_bar_hidden"))
sim("io", "booted", "screenshot", str(out / f"{tag}_0_start.png"))
bad = 0
for n, hidden in enumerate([False, True, False, True], 1):
    ask(cmd="set_status_bar_hidden", hidden=hidden, light_content=False, style="light")
    time.sleep(2)
    ask(cmd="get_status_bar_hidden")  # looks again for the next time
    time.sleep(0.5)
    got = ask(cmd="get_status_bar_hidden")
    bad += got.get("really") != hidden
    print(tag, "wanted", hidden, got)
    sim("io", "booted", "screenshot", str(out / f"{tag}_{n}_{'hidden' if hidden else 'shown'}.png"))
print(tag, "wrong:", bad)
if tag == "new":
    sys.exit(1 if bad else 0)
