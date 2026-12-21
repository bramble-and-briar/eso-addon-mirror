#!/usr/bin/env python3

"""
Voice of Aurbis — Webhook Bridge Watcher

Reads the ESO SavedVariables file written by the Voice of Aurbis addon and posts
zone changes to a Discord webhook. Your server's bot receives the webhook and
moves you to the matching voice channel.

Run directly: python3 aurbis_bridge.py

Dependencies: LibAddonMenu-2.0
"""

import json
import os
import re
import sys
import time
import traceback
import urllib.request
import urllib.error
import urllib.parse
import ssl
import webbrowser


def get_base_path():
    """Return the directory where config.json should live.

    Next to the .exe when running as a compiled binary (Nuitka onefile
    unpacks to a temp directory at runtime, so __file__ points there and
    is not usable for persistent config). Next to the .py source when
    running as a plain script.
    """
    argv0 = sys.argv[0] if sys.argv else ""
    if argv0.lower().endswith(".exe"):
        return os.path.dirname(os.path.abspath(argv0))
    return os.path.dirname(os.path.abspath(__file__))


CONFIG_FILE = os.path.join(get_base_path(), "config.json")

DISCORD_INVITE_URL = "https://discord.gg/gWaDrMPhge"

BRIDGE_CODE_LENGTH = 32

FIELD_PATTERNS = {
    "lastWorld": r'\["lastWorld"\]\s*=\s*"([^"]*)"',
    "lastZone":  r'\["lastZone"\]\s*=\s*"([^"]*)"',
    "lastZoneId": r'\["lastZoneId"\]\s*=\s*(\d+)',
    "bridgeCode": r'\["bridgeCode"\]\s*=\s*"([^"]*)"',
}


def find_default_save_file():
    """Auto-detect the ESO SavedVariables path across Windows/Proton/Wine/Linux."""
    home = os.path.expanduser("~")

    candidates = []

    # Windows native
    candidates.append(os.path.join(home, "Documents", "Elder Scrolls Online",
                                   "live", "SavedVariables", "VoiceOfAurbis.lua"))

    # Steam/Proton/Wine (Linux)
    steam_prefixes = [
        os.path.join(home, ".steam", "steam", "steamapps", "compatdata", "306130",
                     "pfx", "drive_c", "users", "steamuser", "Documents",
                     "Elder Scrolls Online", "live", "SavedVariables", "VoiceOfAurbis.lua"),
        os.path.join(home, ".local", "share", "Steam", "steamapps", "compatdata", "306130",
                     "pfx", "drive_c", "users", "steamuser", "Documents",
                     "Elder Scrolls Online", "live", "SavedVariables", "VoiceOfAurbis.lua"),
        os.path.join(home, ".wine", "drive_c", "users", "steamuser", "Documents",
                     "Elder Scrolls Online", "live", "SavedVariables", "VoiceOfAurbis.lua"),
    ]
    candidates.extend(steam_prefixes)

    for path in candidates:
        if os.path.exists(path):
            return path

    return None


def prompt_config():
    print("=== Voice of Aurbis — First Run Setup ===")
    print()
    default_save_file = find_default_save_file()
    if default_save_file:
        save_file = default_save_file
        print(f"Using default SavedVariables file: {save_file}")
    else:
        print("VoiceOfAurbis.lua not found at default locations.")
        print("Install the addon, zone in ESO at least once, then run this again.")
        answer = input("Continue anyway and enter path manually? (y/n): ").strip().lower()
        if answer != "y":
            print("Cancelled.")
            sys.exit(1)
        save_file = input("Full path to VoiceOfAurbis.lua: ").strip().strip('"')
        while not save_file:
            save_file = input("Path is required: ").strip().strip('"')

    webhook_url = "https://i4750029.eero.online/move"

    print()
    print(f"Join the Voice of Aurbis Discord server: {DISCORD_INVITE_URL}")
    open_discord = input("Open this link in your browser? (y/n): ").strip().lower()
    if open_discord == "y":
        webbrowser.open(DISCORD_INVITE_URL)

    poll = 10.0

    config = {
        "save_file": save_file,
        "poll_interval": poll,
    }

    with open(CONFIG_FILE, "w", encoding="utf-8") as f:
        json.dump(config, f, indent=4)

    print(f"\nConfig saved to {CONFIG_FILE}")
    print("Keep your bridge code secret — it authenticates your moves.")
    print()
    return config


def load_config(path):
    if not os.path.exists(path):
        return prompt_config()

    try:
        with open(path, "r", encoding="utf-8") as f:
            config = json.load(f)
    except (json.JSONDecodeError, OSError) as exc:
        print(f"Config file is invalid ({exc}). Running first-run setup instead.")
        return prompt_config()

    defaults = {
        "save_file": "",
        "webhook_url": "",
        "poll_interval": 5.0,
    }
    for key, default in defaults.items():
        if key not in config:
            config[key] = default

    if not config.get("save_file") or not config.get("webhook_url"):
        print("Config missing required values. Running first-run setup.")
        return prompt_config()

    return config


def parse_sv(path):
    """Extract zone/voice data from the ESO SavedVariables lua file."""
    if not os.path.exists(path):
        print(f"[Watcher] File not found: {path}")
        return None
    try:
        with open(path, "r", encoding="utf-8") as fh:
            content = fh.read()
    except OSError:
        return None

    data = {}
    for key, pattern in FIELD_PATTERNS.items():
        m = re.search(pattern, content)
        if m:
            val = m.group(1)
            data[key] = int(val) if key == "lastZoneId" else val
    return data or None


def channel_name(data):
    world = data.get("lastWorld", "Unknown")
    zone = data.get("lastZone", "Unknown")
    clean_world = world.replace(" Megaserver", "")
    return f"{zone} - {clean_world}"


def post_to_relay(url, code, channel_name):
    """POST a move request over verified HTTPS (TLS) to the Voice of Aurbis relay."""
    parsed = urllib.parse.urlparse(url.strip())
    if parsed.scheme != "https":
        print("[Relay] Security error: Refusing non-HTTPS relay URL.")
        return False

    if not url.endswith("/move"):
        url = url.rstrip("/") + "/move"

    payload = json.dumps({"code": code, "channel": channel_name}).encode("utf-8")
    req = urllib.request.Request(url, data=payload, method="POST")
    req.add_header("Content-Type", "application/json")
    req.add_header("Authorization", f"Bearer {code}")
    req.add_header("User-Agent", "VoiceOfAurbisBridge/1.0")

    # Enforce strict TLS certificate & hostname verification
    tls_context = ssl.create_default_context()

    try:
        with urllib.request.urlopen(req, timeout=10, context=tls_context) as resp:
            return resp.status == 200
    except ssl.SSLCertVerificationError as e:
        print(f"[Relay] TLS certificate verification failed: {e}")
        return False
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"[Relay] HTTP {e.code}: {body}")
        return False
    except Exception as e:
        print(f"[Relay] Request error: {e}")
        return False


def main():
    config = prompt_config()

    save_file = config["save_file"]
    relay_url = "https://i4750029.eero.online/move"
    poll = float(config.get("poll_interval", 5.0))

    print("Voice of Aurbis bridge started")
    print("Press Ctrl+C to stop.")
    print()

    last_data = None
    retry_after = 0  # timestamp when a failed check may be retried
    next_periodic = 0  # timestamp when next periodic re-check is due

    while True:
        try:
            now = time.time()
            data = parse_sv(save_file)

            # Prefer bridge code from SavedVariables; only accept if exactly 32 chars
            code = ""
            if data and data.get("bridgeCode") and len(data["bridgeCode"]) == BRIDGE_CODE_LENGTH:
                code = data["bridgeCode"]
            elif config.get("code"):
                code = config["code"]

            check_name = None
            do_check = False

            if data:
                name = channel_name(data)
                zone_changed = last_data is None or channel_name(last_data) != name

                if zone_changed:
                    print(f"Zone change detected: {name}")
                    if now >= retry_after:
                        do_check = True
                        check_name = name
                    else:
                        print(f"Waiting {int(retry_after - now)}s before retrying server check...")
                elif now >= next_periodic:
                    do_check = True
                    check_name = name

                if not do_check and last_data is None:
                    last_data = data

            if do_check:
                if zone_changed:
                    print("Checking with server...")
                if post_to_relay(relay_url, code, check_name):
                    if zone_changed:
                        print("Check successful.")
                    last_data = data
                    next_periodic = now + 60
                    retry_after = 0
                else:
                    print("Check failed. Make sure you are in the Enable Voice channel.\nMake sure that you have your bridge code in the addon's settings in ESO as well!")
                    retry_after = now + 15

        except KeyboardInterrupt:
            print("\nStopping bridge.")
            break
        except Exception as exc:
            print(f"Loop error: {exc}")
            traceback.print_exc()

        time.sleep(poll)


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Fatal error: {exc}")
        traceback.print_exc()
        sys.exit(1)
