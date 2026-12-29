"""Uses windows of Blood programs from a test, over `blood-ui-mcp`, as Claude does.

    sys.path.insert(0, "../blood_lib/testing")
    from blood_ui import Ui, pixels
    with Ui() as ui:
        ui("ui_start", window="test_mine", command=["/full/path/program"])
        ui("ui_click", on="Save")
        assert "Saved" in ui("ui_elements", find="status")
        wide, high, rows = pixels(ui.picture("ui_screenshot"))
        ui("ui_stop", window="test_mine")
"""
import base64, json, os, shutil, struct, subprocess, zlib

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def server():
    """What BLOOD_UI_MCP says, or what is built here, or what is installed."""
    for p in (os.environ.get("BLOOD_UI_MCP"), f"{HERE}/target/blood-ui-mcp", os.path.expanduser("~/hero/bin/blood-ui-mcp"), shutil.which("blood-ui-mcp")):
        if p and os.path.exists(p): return p
    raise SystemExit("no blood-ui-mcp: run `make mcp` in blood_lib")


class Refused(Exception): pass


class Ui:
    def __init__(self, before=()):
        """`before`: words before the command, such as `["sudo", "-n", "env", "HOME=/root"]` for the windows of another account."""
        self.p = subprocess.Popen([*before, server()], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        self.n = 0
        self.ask("initialize", protocolVersion="2025-06-18", capabilities={}, clientInfo={"name": "test", "version": "1"})
        self.send(method="notifications/initialized")

    def __enter__(self): return self

    def __exit__(self, *_):
        self.p.stdin.close()
        self.p.wait(5)

    def send(self, **m):
        self.p.stdin.write(json.dumps({"jsonrpc": "2.0", **m}) + "\n")
        self.p.stdin.flush()

    def ask(self, method, **params):
        self.n += 1
        self.send(id=self.n, method=method, params=params)
        for line in self.p.stdout:
            r = json.loads(line)
            if r.get("id") == self.n:
                if "error" in r: raise RuntimeError(r["error"])
                return r["result"]
        raise RuntimeError("blood-ui-mcp ended")

    def content(self, tool, **args):
        r = self.ask("tools/call", name=tool, arguments=args)
        if r.get("isError"): raise Refused(r["content"][0]["text"])
        return r["content"]

    def __call__(self, tool, **args):
        """The text of the answer. `Refused` when it cannot be done."""
        return "\n".join(c["text"] for c in self.content(tool, **args) if c["type"] == "text")

    def picture(self, tool, **args):
        """The PNG of the answer: of `ui_screenshot`, or of an action with `picture=True`."""
        return next(base64.b64decode(c["data"]) for c in self.content(tool, **args) if c["type"] == "image")

    def refused(self, tool, **args):
        """The reason why it is refused. An error when it is not."""
        try: self.content(tool, **args)
        except Refused as e: return str(e)
        raise AssertionError(f"{tool} {args} was not refused")


def pixels(data):
    """Width, height and rows of (red, green, blue), of a PNG with 8 bits."""
    w, h, depth, kind = struct.unpack(">IIBB", data[16:26])
    assert depth == 8 and kind in (2, 6), (depth, kind)
    n, at, z = {2: 3, 6: 4}[kind], 8, b""
    while at < len(data):
        size, = struct.unpack(">I", data[at:at + 4])
        if data[at + 4:at + 8] == b"IDAT": z += data[at + 8:at + 8 + size]
        at += size + 12
    raw, rows, old = zlib.decompress(z), [], bytearray(w * n)
    for y in range(h):
        f, row = raw[y * (w * n + 1)], bytearray(raw[y * (w * n + 1) + 1:(y + 1) * (w * n + 1)])
        for i in range(w * n):
            a, b, c = row[i - n] if i >= n else 0, old[i], old[i - n] if i >= n else 0
            if f == 1: row[i] = row[i] + a & 255
            elif f == 2: row[i] = row[i] + b & 255
            elif f == 3: row[i] = row[i] + (a + b) // 2 & 255
            elif f == 4:
                p = a + b - c
                row[i] = row[i] + min((abs(p - a), 0, a), (abs(p - b), 1, b), (abs(p - c), 2, c))[2] & 255
        rows.append(row)
        old = row
    return w, h, [[tuple(r[i * n:i * n + 3]) for i in range(w)] for r in rows]
