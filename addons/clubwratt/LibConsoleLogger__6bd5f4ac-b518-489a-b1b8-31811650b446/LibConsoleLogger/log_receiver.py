#!/usr/bin/env python3
"""Simple log receiver for LibConsoleLogger exports.

LibConsoleLogger sends an export as several HTTP GETs (chunks), each in one of two forms:

- `z=<base64>&h=<export>.<chunk>.<chunks>[.a]` (0.8.0+, "Compress exports" on): `z` is a raw DEFLATE stream
  (RFC 1951, no zlib header) holding whole lines; every chunk is a complete stream by itself. `h` names the
  chunk, with `.a` when it is sent again. The receiver writes the line the library would have put in front,
  `[LibConsoleLogger] --- export 12 chunk 3/7 ---`, then the inflated text.
- `d=<base64>`: the text itself, which carries that line already and may start or end inside a line.

Both use URL-safe base64 (RFC 4648: '-' and '_' instead of '+' and '/'). This receiver MUST NOT inject
newlines of its own or otherwise transform the stream, or the reconstructed export will be corrupted.

Optional filtering:
- If you pass `--filter`, output becomes a filtered *view* of the stream (line-based).
- For a faithful reconstruction, do NOT use `--filter`.

`--decode` reads request URLs (or paths) from stdin, one per line, and writes what they carry to stdout
without listening: the library's tests use it, so they exercise the code that serves a real export.
"""

import argparse
import base64
import http.server
import re
import sys
import urllib.parse
import zlib

parser = argparse.ArgumentParser(description="Receive LibConsoleLogger exports over HTTP.")
parser.add_argument("port", nargs="?", type=int, default=7878, help="Port to listen on (default: 7878)")
parser.add_argument(
    "--filter",
    dest="filter_pattern",
    default=None,
    help="Regex filter (only output lines that match). Example: --filter 'GUILD|NODE'",
)
parser.add_argument(
    "--decode",
    action="store_true",
    help="Decode request URLs read from stdin (one per line) to stdout, then exit",
)
args = parser.parse_args()

PORT = args.port
FILTER_RE = re.compile(args.filter_pattern) if args.filter_pattern else None
PENDING = ""
NAME = "LibConsoleLogger"
# The most text one packed chunk may inflate to. A chunk the library sends is at most ~6 KB packed, which
# DEFLATE cannot turn into more than ~6 MB; anything past this is not an export and is not held in memory.
MAX_CHUNK_TEXT_BYTES = 8 * 1024 * 1024


def chunk_line(header, note=""):
    """The line a packed chunk goes under, from its `h` parameter: export.chunk.chunks[.a]."""
    parts = (header or "").split(".")
    if len(parts) >= 3 and all(part.isdigit() for part in parts[:3]):
        again = ", sent again" if "a" in parts[3:] else ""
        return f"[{NAME}] --- export {parts[0]} chunk {parts[1]}/{parts[2]}{again}{note} ---\n"
    return f"[{NAME}] --- export ? chunk ?/? (h={header!r}){note} ---\n"


def decode_query(query):
    """The text one request carries; "" when it carries none."""
    # Parse the query string by hand so '+' from legacy (non-URL-safe) exports survives.
    params = {}
    for part in query.split("&"):
        key, _, value = part.partition("=")
        if key in ("d", "z", "h") and key not in params:
            # Preserve '+' and only unquote %XX escapes.
            params[key] = urllib.parse.unquote(value)

    if params.get("z"):
        try:
            # altchars maps URL-safe '-_' to '+/'.
            packed = base64.b64decode(params["z"], altchars=b"-_")
            inflater = zlib.decompressobj(-15)
            raw = inflater.decompress(packed, MAX_CHUNK_TEXT_BYTES)
            if inflater.unconsumed_tail:
                raise ValueError(f"it holds more than {MAX_CHUNK_TEXT_BYTES // (1024 * 1024)} MB of text")
            text = raw.decode("utf-8", errors="replace")
        except Exception as error:
            # A chunk that cannot be read leaves its line behind, so the gap in the log has a reason.
            return chunk_line(params.get("h"), f" could not be read: {error}")
        return chunk_line(params.get("h")) + text

    if params.get("d"):
        try:
            # Legacy '+/' input still decodes.
            return base64.b64decode(params["d"], altchars=b"-_").decode("utf-8", errors="replace")
        except Exception:
            # Keep receiver resilient; a bad chunk shouldn't kill the server.
            return ""
    return ""


def emit(decoded):
    """Write decoded text WITHOUT adding a newline (or, with --filter, the full lines that match)."""
    global PENDING
    if not decoded:
        return
    if FILTER_RE is None:
        sys.stdout.write(decoded)
        sys.stdout.flush()
        return
    # Chunk boundaries can split lines; buffer and filter only on full lines.
    PENDING += decoded
    while True:
        nl = PENDING.find("\n")
        if nl < 0:
            break
        line = PENDING[: nl + 1]
        PENDING = PENDING[nl + 1 :]
        if FILTER_RE.search(line):
            sys.stdout.write(line)
    sys.stdout.flush()


if args.decode:
    for line in sys.stdin:
        line = line.strip()
        if line:
            emit(decode_query(urllib.parse.urlparse(line).query))
    sys.exit(0)


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass  # Suppress default logging

    def do_GET(self):
        try:
            emit(decode_query(urllib.parse.urlparse(self.path).query))
        except Exception:
            # Keep receiver resilient; a bad request shouldn't kill the server.
            pass

        # Auto-close response (lets the in-game webview close itself per chunk)
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        html = """<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>Logs submitted</title>
    <style>
      :root {
        --bg: #0f8a3a;
        --fg: #f0fff4;
        --card-bg: rgba(255, 255, 255, 0.14);
        --card-border: rgba(255, 255, 255, 0.22);
      }

      html,
      body {
        height: 100%;
        margin: 0;
      }

      body {
        background: radial-gradient(1200px 700px at 50% 35%, rgba(255, 255, 255, 0.18), transparent 55%),
          var(--bg);
        display: flex;
        align-items: center;
        justify-content: center;
        font-family: system-ui, -apple-system, Segoe UI, Roboto, Helvetica, Arial, sans-serif;
        color: var(--fg);
      }

      .card {
        width: min(520px, calc(100vw - 40px));
        padding: 34px 28px;
        border-radius: 18px;
        background: var(--card-bg);
        border: 1px solid var(--card-border);
        box-shadow: 0 18px 50px rgba(0, 0, 0, 0.28);
        backdrop-filter: blur(10px);
        text-align: center;
      }

      .icon {
        width: 90px;
        height: 90px;
        margin: 0 auto 16px auto;
        border-radius: 999px;
        border: 3px solid rgba(240, 255, 244, 0.85);
        display: flex;
        align-items: center;
        justify-content: center;
      }

      .icon svg {
        width: 44px;
        height: 44px;
        stroke: var(--fg);
        stroke-width: 6;
        fill: none;
        stroke-linecap: round;
        stroke-linejoin: round;
      }

      h1 {
        margin: 0;
        font-size: 22px;
        font-weight: 650;
        letter-spacing: 0.2px;
      }

      p {
        margin: 10px 0 0 0;
        font-size: 14px;
        opacity: 0.88;
      }
    </style>
  </head>
  <body>
    <div class="card" role="status" aria-live="polite">
      <div class="icon" aria-hidden="true">
        <svg viewBox="0 0 52 52">
          <path d="M14 27 L22 35 L38 18" />
        </svg>
      </div>
      <h1>Logs submitted successfully</h1>
      <p>You can close this window.</p>
    </div>
    <script>
      // Keep the chunked export flow smooth: auto-close when allowed, but
      // render a decent success screen if the webview/browser stays open.
      setTimeout(function () {
        try {
          window.close();
        } catch (e) {}
      }, 200);
    </script>
  </body>
</html>
"""
        self.wfile.write(html.encode("utf-8", errors="replace"))


if FILTER_RE is None:
    print(f"Listening on port {PORT}", file=sys.stderr)
else:
    print(f"Listening on port {PORT} (filter={args.filter_pattern})", file=sys.stderr)
http.server.HTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
