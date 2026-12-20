#!/usr/bin/env python3
import argparse
import hashlib
import importlib.util
import json
import math
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile


def _missing_python_packages():
    missing = []
    if importlib.util.find_spec('yaml') is None:
        missing.append(('PyYAML', 'pip install pyyaml'))
    if importlib.util.find_spec('PIL') is None:
        missing.append(('Pillow', 'pip install pillow'))
    return missing


_missing = _missing_python_packages()
if _missing:
    print("[atlas] Missing required Python packages:")
    for name, cmd in _missing:
        print(f"[atlas]   {name:10s}  →  {cmd}")
    print("[atlas] Install them and re-run.")
    sys.exit(1)

import yaml
import PIL
from PIL import Image

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SETTINGS_FILE = os.path.join(SCRIPT_DIR, 'settings.yaml')
ATLASES_FILE = os.path.join(SCRIPT_DIR, 'atlases.yaml')
OUTPUT_DIR = os.path.join(SCRIPT_DIR, 'out')

DEFAULT_EXTRACTOR_ARGS = ['{manifest}', '{output}']
CACHE_VERSION = 2


def log(msg, indent=0):
    print("  " * indent + f"[atlas] {msg}", flush=True)


def warn(msg):
    print(f"[atlas]   [WARN] {msg}", flush=True)


def error(msg):
    print(f"[atlas]   [ERROR] {msg}", flush=True)


def normalize_root(path):
    return os.path.normpath(os.path.abspath(path))


def resolve_path(path):
    if not path:
        return path
    if os.path.isabs(path):
        return normalize_root(path)
    return normalize_root(os.path.join(SCRIPT_DIR, path))


def looks_like_eso_path(icon_path):
    return icon_path.startswith('/') or icon_path.lower().startswith('esoui/')


def resolve_direct_icon(icon_path):
    p = resolve_path(icon_path)
    return p if os.path.isfile(p) else None


def resolve_icon(icon_path, icon_map):
    if icon_path.startswith('/'):
        return icon_map.find(icon_path)
    direct = resolve_direct_icon(icon_path)
    if direct:
        return direct
    return icon_map.find(icon_path)


def find_extractor_in_path():
    names = ["ESOExtractData.exe", "ESOExtractData",
             "esoextractdata.exe", "esoextractdata"]
    dirs = [p for p in os.environ.get("PATH", "").split(os.pathsep)
            if p and os.path.isdir(p)]
    dirs += [
        r"C:\Tools\ESOExtractData",
        r"C:\Program Files\ESOExtractData",
        os.path.expanduser("~/ESOExtractData"),
        os.path.expanduser("~/tools/ESOExtractData"),
        os.path.join(SCRIPT_DIR, "tools"),
    ]
    for d in dirs:
        for n in names:
            c = os.path.join(d, n)
            if os.path.isfile(c):
                return c
    return None


def _is_imagemagick(path):
    """Confirm the binary is actually ImageMagick, not Windows' convert.exe."""
    try:
        r = subprocess.run(
            [path, '-version'],
            capture_output=True, text=True, timeout=10,
        )
    except Exception:
        return False
    return 'ImageMagick' in (r.stdout + r.stderr)


def _imagemagick_candidates():
    seen = set()
    out = []
    for name in ('magick', 'magick.exe', 'convert', 'convert.exe'):
        p = shutil.which(name)
        if p and p not in seen:
            seen.add(p)
            out.append(p)
    if os.name == 'nt':
        import glob
        bases = [
            os.environ.get('ProgramFiles', r'C:\Program Files'),
            os.environ.get('ProgramFiles(x86)', r'C:\Program Files (x86)'),
        ]
        for base in bases:
            for pat in ('ImageMagick-*', 'ImageMagick*'):
                for d in glob.glob(os.path.join(base, pat)):
                    for name in ('magick.exe', 'convert.exe'):
                        c = os.path.join(d, name)
                        if os.path.isfile(c) and c not in seen:
                            seen.add(c)
                            out.append(c)
    return out


def detect_image_magick():
    for p in _imagemagick_candidates():
        if _is_imagemagick(p):
            # 'magick' is IM7; otherwise IM6-style 'convert'.
            flavor = 'magick' if os.path.basename(p).lower().startswith('magick') else 'convert'
            return p, flavor
    return None, None


def resolve_extractor_path(settings, cli_extractor=None):
    """Best-effort resolution of the extractor path from CLI > settings > PATH."""
    if cli_extractor:
        return resolve_path(cli_extractor)
    extractor_cfg = settings.get('extractor') if settings else None
    if extractor_cfg:
        raw = extractor_cfg if isinstance(extractor_cfg, str) else extractor_cfg.get('command', '')
        if raw:
            p = resolve_path(raw)
            if os.path.isfile(p):
                return p
            # Fall back to PATH lookup for bare command names.
            which = shutil.which(raw)
            if which:
                return which
    return find_extractor_in_path()


def check_dependencies(settings, cli_extractor=None):
    magick_path, _ = detect_image_magick()
    ext_path = resolve_extractor_path(settings, cli_extractor)

    parts = [f"PyYAML {yaml.__version__}", f"Pillow {PIL.__version__}"]
    errors = []

    if magick_path:
        parts.append("ImageMagick")
    else:
        errors.append(
            "ImageMagick not found. Install it and make sure 'magick' "
            "(or 'convert') is on PATH."
        )

    if ext_path and os.path.isfile(ext_path):
        parts.append("EsoExtractData")
    else:
        errors.append(
            "EsoExtractData not found. Set 'extractor' in settings.yaml "
            "or pass --extractor <path>."
        )

    log(f"Dependencies: {', '.join(parts)}")

    if errors:
        for e in errors:
            error(e)
        log("Aborting: required dependencies are missing.")
        sys.exit(1)


def load_yaml(path):
    with open(path, 'r', encoding='utf-8') as f:
        return yaml.safe_load(f) or {}


def find_game_installations():
    subpaths = [
        r"SteamLibrary\steamapps\common\Zenimax Online\The Elder Scrolls Online",
        r"Program Files (x86)\Zenimax Online\The Elder Scrolls Online",
        r"Program Files\Zenimax Online\The Elder Scrolls Online",
        r"Games\The Elder Scrolls Online",
        r"Games\Zenimax Online\The Elder Scrolls Online",
    ]
    roots = []
    for drive in "CDEFGHIJKLMNOPQRSTUVWXYZ":
        for sp in subpaths:
            p = f"{drive}:\\{sp}"
            if os.path.isdir(p):
                roots.append(p)
    return roots


def find_mnf_files(root):
    found = []
    for dirpath, _, files in os.walk(root):
        for f in files:
            if f.lower().endswith('.mnf'):
                found.append(os.path.join(dirpath, f))
    return found


def normalize_extractor(settings, cli_path):
    ext = cli_path or settings.get('extractor')
    if not ext:
        path = find_extractor_in_path()
        return {'command': path, 'args': DEFAULT_EXTRACTOR_ARGS} if path else None
    if isinstance(ext, str):
        return {'command': resolve_path(ext), 'args': DEFAULT_EXTRACTOR_ARGS}
    return {'command': resolve_path(ext['command']),
            'args': ext.get('args', DEFAULT_EXTRACTOR_ARGS)}


def expected_extracted_path(out_dir, icon_path):
    rel = icon_path.lstrip('/').replace('/', os.sep)
    return os.path.join(out_dir, rel)


def extract_icon(extractor, mnf, out_dir, icon_path):
    expected = expected_extracted_path(out_dir, icon_path)
    if os.path.isfile(expected):
        return True
    cmd = [extractor['command']]
    for a in extractor['args']:
        cmd.append(a.format(manifest=mnf, output=out_dir))
    cmd.extend(['-n', os.path.basename(icon_path)])
    try:
        subprocess.run(cmd, check=True,
                       stdout=subprocess.DEVNULL,
                       stderr=subprocess.PIPE, text=True)
    except subprocess.CalledProcessError:
        return False
    except FileNotFoundError:
        warn(f"extractor not found: {extractor['command']}")
        return False
    return os.path.isfile(expected)


def extract_missing(extractor, manifests, out_dir, icon_paths):
    os.makedirs(out_dir, exist_ok=True)
    total = len(icon_paths)
    log(f"Extracting {total} icons "
        f"({len(manifests)} manifests, basename filter, one process per try)")
    found = 0
    for idx, icon in enumerate(icon_paths, 1):
        label = f"[{idx:>3}/{total}] {os.path.basename(icon)}"
        if os.path.isfile(expected_extracted_path(out_dir, icon)):
            found += 1
            log(f"  {label}  → cached")
            continue
        hit = None
        for mnf in manifests:
            if extract_icon(extractor, mnf, out_dir, icon):
                hit = mnf
                break
        if hit:
            found += 1
            log(f"  {label}  → {os.path.basename(hit)}")
        else:
            log(f"  {label}  → NOT FOUND")
    log(f"Extraction done: {found}/{total} icons found")


def _lookup_rel(icon_path, present_set):
    rel = icon_path.lstrip('/')
    if rel in present_set:
        return True
    if rel.startswith('esoui/') and rel[6:] in present_set:
        return True
    if 'art/' in rel:
        tail = rel[rel.find('art/'):]
        if tail in present_set:
            return True
    if os.path.basename(icon_path) in present_set:
        return True
    return False


def find_missing_eso_icons(required_eso_icons, dirs):
    present = set()
    for root in dirs:
        if not os.path.isdir(root):
            continue
        for dirpath, _, files in os.walk(root):
            for f in files:
                if not f.lower().endswith('.dds'):
                    continue
                full = os.path.join(dirpath, f)
                rel = os.path.relpath(full, root).replace(os.sep, '/')
                present.add(rel)
                present.add(f)
    return [i for i in required_eso_icons if not _lookup_rel(i, present)]


class IconMap:
    def __init__(self, cache_path, no_cache=False, fallback_dirs=None):
        self.cache_path = cache_path
        self.no_cache = no_cache
        self.fallback_dirs = [normalize_root(d) for d in (fallback_dirs or [])]
        self.cache = self._load_cache() if not no_cache else {
            'version': CACHE_VERSION, 'roots': {}
        }
        self.mapping = {}
        self._dirty = False

    def _load_cache(self):
        if os.path.isfile(self.cache_path):
            try:
                with open(self.cache_path, 'r', encoding='utf-8') as f:
                    data = json.load(f)
                if data.get('version') == CACHE_VERSION:
                    return data
            except Exception:
                pass
        return {'version': CACHE_VERSION, 'roots': {}}

    def _save_cache(self):
        if self.no_cache:
            return
        try:
            with open(self.cache_path, 'w', encoding='utf-8') as f:
                json.dump(self.cache, f, indent=2, sort_keys=True)
        except Exception as e:
            warn(f"failed to write cache: {e}")

    def _scan_dir(self, dirpath):
        entries = []
        try:
            with os.scandir(dirpath) as it:
                for entry in it:
                    try:
                        if not entry.is_file():
                            continue
                    except OSError:
                        continue
                    if not entry.name.lower().endswith('.dds'):
                        continue
                    try:
                        st = entry.stat()
                    except OSError:
                        continue
                    entries.append((entry.name, st.st_size, int(st.st_mtime)))
        except OSError:
            return []
        entries.sort()
        return entries

    def _hash_entries(self, entries):
        h = hashlib.sha256()
        for name, size, mtime in entries:
            h.update(f'{name}|{size}|{mtime}\n'.encode('utf-8'))
        return h.hexdigest()

    def scan_root(self, root):
        root = normalize_root(root)
        if not os.path.isdir(root):
            return
        cache_root = self.cache['roots'].setdefault(root, {'dirs': {}})
        old_dirs = cache_root['dirs']
        new_dirs = {}
        hit = miss = files = 0

        for dirpath, _, _ in os.walk(root):
            dirpath = normalize_root(dirpath)
            entries = self._scan_dir(dirpath)
            if not entries:
                continue
            h = self._hash_entries(entries)
            cached = old_dirs.get(dirpath)
            if cached and cached.get('hash') == h:
                hit += 1
                files += len(entries)
                self._merge(cached['entries'])
                new_dirs[dirpath] = cached
            else:
                miss += 1
                files += len(entries)
                entries_map = {}
                for name, _, _ in entries:
                    full = os.path.join(dirpath, name)
                    rel = os.path.relpath(full, root).replace(os.sep, '/')
                    entries_map[rel] = full
                    entries_map.setdefault(name, full)
                self._merge(entries_map)
                new_dirs[dirpath] = {'hash': h, 'entries': entries_map}

        pruned = len(old_dirs) - len(new_dirs)
        if pruned or miss:
            self._dirty = True
        cache_root['dirs'] = new_dirs
        log(f"Indexed {root} ({hit} cached, {miss} rebuilt, {files} files)")

    def _merge(self, entries):
        for k, v in entries.items():
            self.mapping.setdefault(k, v)

    def scan_roots(self, roots):
        roots_abs = [normalize_root(r) for r in roots]
        for r in roots_abs:
            self.scan_root(r)
        for r in list(self.cache['roots'].keys()):
            if r not in roots_abs or not os.path.isdir(r):
                del self.cache['roots'][r]
                self._dirty = True
        if self._dirty:
            self._save_cache()
            self._dirty = False

    def find(self, icon_path):
        rel = icon_path.lstrip('/')
        if rel in self.mapping:
            return self.mapping[rel]
        if rel.startswith('esoui/') and rel[6:] in self.mapping:
            return self.mapping[rel[6:]]
        if 'art/' in rel:
            tail = rel[rel.find('art/'):]
            if tail in self.mapping:
                return self.mapping[tail]
        base = os.path.basename(icon_path)
        if base in self.mapping:
            return self.mapping[base]
        for root in self.fallback_dirs:
            candidate = os.path.join(root, *rel.split('/'))
            if os.path.isfile(candidate):
                return candidate
            if rel.startswith('esoui/'):
                candidate = os.path.join(root, *rel[6:].split('/'))
                if os.path.isfile(candidate):
                    return candidate
        return None


def load_image(path):
    return Image.open(path).convert("RGBA")


def save_dds(img, dds_path):
    magick_path, _ = detect_image_magick()
    if magick_path:
        with tempfile.NamedTemporaryFile(suffix='.png', delete=False) as tmp:
            tmp_png = tmp.name
        try:
            img.save(tmp_png, 'PNG')
            subprocess.run([
                magick_path, tmp_png,
                '-define', 'dds:compression=dxt5',
                '-define', 'dds:mipmaps=0',
                dds_path,
            ], check=True,
               stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
            return True
        except subprocess.CalledProcessError as e:
            warn(f"ImageMagick DDS save failed: {e.stderr.strip()[:200]}")
        finally:
            if os.path.exists(tmp_png):
                os.remove(tmp_png)

    try:
        img.save(dds_path, 'DDS')
        return True
    except Exception as e:
        warn(f"Pillow DDS save failed: {e}")
        return False


def round_up(n, mult=16):
    return ((n + mult - 1) // mult) * mult


def compute_shape(total, shape_str):
    if shape_str:
        cols, rows = map(int, str(shape_str).lower().split('x'))
        return (cols, rows) if cols * rows >= total else None
    cols = math.ceil(math.sqrt(total))
    return (cols, math.ceil(total / cols))


def place_icons(icon_files, icon_size, cols, rows, padding):
    raw_w = cols * icon_size + (cols + 1) * padding
    raw_h = rows * icon_size + (rows + 1) * padding
    W, H = round_up(raw_w), round_up(raw_h)
    atlas_img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for idx, full in enumerate(icon_files):
        img = load_image(full)
        if img.size != (icon_size, icon_size):
            img = img.resize((icon_size, icon_size), Image.LANCZOS)
        col, row = idx % cols, idx // cols
        x = padding + col * (icon_size + padding)
        y = padding + row * (icon_size + padding)
        atlas_img.paste(img, (x, y), img)
    return atlas_img


def save_atlas(atlas_img, output_base, fmt):
    os.makedirs(os.path.dirname(os.path.abspath(output_base)) or '.', exist_ok=True)
    if fmt == 'png':
        path = output_base + '.png'
        atlas_img.save(path, 'PNG')
        return path
    path = output_base + '.dds'
    if save_dds(atlas_img, path):
        return path
    fallback = output_base + '.png'
    atlas_img.save(fallback, 'PNG')
    return fallback


def save_lua(icon_paths, output_base):
    path = output_base + '.lua'
    os.makedirs(os.path.dirname(os.path.abspath(path)) or '.', exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write("return {\n")
        for idx, p in enumerate(icon_paths, start=1):
            f.write(f'    ["{p}"] = {idx},\n')
        f.write("}\n")
    return path


def collect_required_eso_icons(atlases):
    required = set()
    for cfg in atlases:
        for icon in cfg.get('icons', []):
            if looks_like_eso_path(icon):
                required.add(icon)
    return required


def process_atlas(atlas_cfg, icon_map, defaults):
    name = atlas_cfg.get('name')
    if not name:
        return '<unnamed>', {'status': 'error', 'reason': 'no name'}

    icons = atlas_cfg.get('icons', [])
    if not icons:
        return name, {'status': 'error', 'reason': 'no icons'}

    total = len(icons)
    resolved = {}
    missing = []
    for icon in icons:
        r = resolve_icon(icon, icon_map)
        resolved[icon] = r
        if not r:
            missing.append(icon)

    if missing:
        return name, {'status': 'failed', 'reason': 'missing',
                      'total': total, 'missing': missing}

    icon_size = atlas_cfg.get('icon_size', defaults.get('icon_size', 64))
    padding = atlas_cfg.get('padding', defaults.get('padding', 0))
    fmt = atlas_cfg.get('format', defaults.get('format', 'dds'))
    shape_str = atlas_cfg.get('shape', defaults.get('shape'))

    shape = compute_shape(total, shape_str)
    if shape is None:
        return name, {'status': 'failed',
                      'reason': f'shape {shape_str} too small for {total}'}
    cols, rows = shape

    try:
        icon_files = [resolved[i] for i in icons]
        atlas_img = place_icons(icon_files, icon_size, cols, rows, padding)
    except Exception as e:
        return name, {'status': 'failed', 'reason': f'image: {e}'}

    output_base = os.path.join(OUTPUT_DIR, atlas_cfg.get('output', name))
    atlas_path = save_atlas(atlas_img, output_base, fmt)
    lua_path = save_lua(icons, output_base)

    return name, {'status': 'ok', 'total': total,
                  'size': f'{cols}x{rows}',
                  'atlas': atlas_path, 'lua': lua_path}


def print_summary(results):
    ok = failed = errored = 0
    out_dirs = set()

    for name, stats in results:
        if not stats or stats.get('status') not in ('ok', 'failed', 'error'):
            errored += 1
            log(f"  {name}: ERROR")
            continue
        s = stats['status']
        if s == 'ok':
            ok += 1
            log(f"  {name}: OK ({stats['total']} icons, {stats['size']})")
            if stats.get('atlas'):
                out_dirs.add(os.path.dirname(os.path.abspath(stats['atlas'])))
        elif s == 'failed':
            failed += 1
            if stats.get('reason') == 'missing':
                m = stats['missing']
                log(f"  {name}: FAILED ({stats['total'] - len(m)}/{stats['total']}, "
                    f"{len(m)} missing)")
                for icon in m[:20]:
                    log(f"    - {icon}", indent=1)
                if len(m) > 20:
                    log(f"    ... and {len(m) - 20} more", indent=1)
            else:
                log(f"  {name}: FAILED ({stats.get('reason')})")
        else:
            errored += 1
            log(f"  {name}: ERROR ({stats.get('reason')})")

    log("")
    log(f"{ok} OK, {failed} failed, {errored} error")

    for d in sorted(out_dirs):
        if os.path.isdir(d):
            log(f"Output: {pathlib.Path(d).as_uri()}")


def main():
    p = argparse.ArgumentParser(description="Build ESO icon atlases.")
    p.add_argument("--extractor", default=None,
                   help="Override extractor path from settings.")
    p.add_argument("--check-only", action="store_true",
                   help="Only check dependencies and exit.")
    p.add_argument("--no-cache", action="store_true",
                   help="Ignore and do not write the index cache.")
    args = p.parse_args()

    settings = {}
    if os.path.isfile(SETTINGS_FILE):
        settings = load_yaml(SETTINGS_FILE)

    # Hard dependency check: aborts immediately if ImageMagick or the
    # EsoExtractData extractor cannot be located.
    check_dependencies(settings, args.extractor)

    if args.check_only:
        sys.exit(0)

    if not os.path.isfile(ATLASES_FILE):
        print(f"[atlas] Atlases file not found: {ATLASES_FILE}", file=sys.stderr)
        sys.exit(1)

    atlases_data = load_yaml(ATLASES_FILE)
    merged = {**settings.get('defaults', {}), **atlases_data.get('defaults', {})}
    atlases = atlases_data.get('atlases', []) or []
    if not atlases:
        log("No atlases defined.")
        sys.exit(0)

    required_eso = collect_required_eso_icons(atlases)
    total_icons = sum(len(c.get('icons', [])) for c in atlases)
    eso_in_configs = sum(1 for c in atlases for i in c.get('icons', [])
                         if looks_like_eso_path(i))
    log(f"{len(atlases)} atlases, {total_icons} icons "
        f"({eso_in_configs} ESO, {total_icons - eso_in_configs} local)")
    log(f"Output directory: {OUTPUT_DIR}")

    extracted_dirs = settings.get('extracted_dirs', []) or []
    if not extracted_dirs:
        extracted_dirs = ['extracted']
    resolved_extracted = [resolve_path(d) for d in extracted_dirs]
    extraction_dest = resolved_extracted[0]
    os.makedirs(extraction_dest, exist_ok=True)

    game_roots = []
    for path in settings.get('game_roots', []) or []:
        resolved = resolve_path(path)
        if os.path.isdir(resolved):
            game_roots.append(resolved)
    if not game_roots:
        game_roots = find_game_installations()

    manifests = []
    for r in game_roots:
        manifests.extend(find_mnf_files(r))
    manifests = list(dict.fromkeys(manifests))

    extractor = normalize_extractor(settings, args.extractor)

    if required_eso:
        missing = find_missing_eso_icons(required_eso, resolved_extracted)
        if not missing:
            pass
        elif not extractor:
            warn(f"{len(missing)} ESO icons missing, no extractor configured")
        elif not manifests:
            warn(f"{len(missing)} ESO icons missing, no manifests found")
        else:
            extract_missing(extractor, manifests, extraction_dest, missing)

    cache_path = resolve_path(settings.get('index_cache', 'icon_index.json'))
    icon_map = IconMap(cache_path, no_cache=args.no_cache,
                       fallback_dirs=resolved_extracted)
    icon_map.scan_roots(resolved_extracted)

    log(f"Building atlases...")
    results = [process_atlas(cfg, icon_map, merged) for cfg in atlases]
    print_summary(results)


if __name__ == "__main__":
    main()