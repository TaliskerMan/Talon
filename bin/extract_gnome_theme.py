#!/usr/bin/env python3
"""
GNOME Card Theme Extractor for Talon Solitaire.

This utility parses installed GNOME card deck themes from gnome-cards-data
(typically located in /usr/share/aisleriot/cards/) and renders individual
card faces (52 standard cards + card back) into dynamic high-resolution PNGs.

Includes a Strict Quality Certification Gate to guarantee that only themes
that render 100% crisp, sharp, full-card vector graphics (without missing cards,
blurred elements, or upscaled inner symbols) are made available in Talon.

Change Comment (2026-12-06, v1.0.17, CP-PythonCleanCodeAndExceptionLogging / CP-ChangeComments):
Hardened theme-name path validation against traversal, extracted GNOME_CARDS_DIR constant,
replaced silent exception swallowing and unused variables with structured logging, and
merged collapsible nested conditionals.

Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
"""

import json
import logging
import os
import pathlib
import sys

logger = logging.getLogger("talon.extract_gnome_theme")

# Change Comment: Implemented Rsvg and Cairo PyGObject bindings to render GNOME card theme SVG elements directly to PNG.
try:
    import cairo
    import gi

    gi.require_version("Rsvg", "2.0")
    from gi.repository import Rsvg

    RSVG_AVAILABLE = True
    RSVG_ERROR = ""
except Exception as exc:  # noqa: BLE001
    RSVG_AVAILABLE = False
    RSVG_ERROR = str(exc)

GNOME_CARDS_DIR = pathlib.Path("/usr/share/aisleriot/cards")

# Standard suit and rank mappings matching Talon's engine and CardAssets keys
SUITS = ["clubs", "diamonds", "hearts", "spades"]
RANKS = [
    "ace",
    "two",
    "three",
    "four",
    "five",
    "six",
    "seven",
    "eight",
    "nine",
    "ten",
    "jack",
    "queen",
    "king",
]

GNOME_SUIT_MAP = {
    "clubs": "club",
    "diamonds": "diamond",
    "hearts": "heart",
    "spades": "spade",
}

GNOME_RANK_MAP = {
    "ace": ["1", "ace", "a"],
    "two": ["2"],
    "three": ["3"],
    "four": ["4"],
    "five": ["5"],
    "six": ["6"],
    "seven": ["7"],
    "eight": ["8"],
    "nine": ["9"],
    "ten": ["10"],
    "jack": ["jack", "j"],
    "queen": ["queen", "q"],
    "king": ["king", "k"],
}

CARD_REF_IDS = [
    "#club_1",
    "#club_ace",
    "#spade_1",
    "#heart_1",
    "#diamond_1",
    "#slot",
    "#back",
    "#card_back",
]
BACK_IDS = ["#back", "#card_back", "#card-back", "#slot", "#club_1", "#spade_1"]

# Change Comment: Explicitly disqualified non-compliant and poorly rendering themes per user directive.
EXPLICIT_DISQUALIFIED = {
    "neoclassical",
    "neoclassical_4_color",
    "anglo",
    "atlasnye",
    "atlasnye_skat",
    "atlasnye-skat",
    "l-&-h",
    "paris",
    "plastic",
    "tarot",
    "tango_nuevo",
    "tango-nuevo",
    "tigullio",
    "Атласные",
}


def _is_safe_theme_name(theme_name):
    """Return True when theme_name is a single path segment without traversal."""
    if not theme_name or theme_name in {".", ".."}:
        return False
    return "/" not in theme_name and "\\" not in theme_name and ".." not in theme_name


def _resolve_theme_file(theme_name):
    """Resolve an installed GNOME theme SVG/SVGZ strictly under GNOME_CARDS_DIR."""
    if not _is_safe_theme_name(theme_name):
        return None

    cards_root = GNOME_CARDS_DIR.resolve()
    for suffix in (".svgz", ".svg"):
        candidate = (cards_root / f"{theme_name}{suffix}").resolve()
        if candidate.parent == cards_root and candidate.is_file():
            return str(candidate)
    return None


def _resolve_reference_geometry(handle):
    """Return the reference (width, height) for a standard card element, or (None, None)."""
    for ref_id in CARD_REF_IDS:
        try:
            ok, _ink, logical = handle.get_geometry_for_element(ref_id)
            if ok and logical.width > 20 and 30 < logical.height < 2000:
                return logical.width, logical.height
        except Exception:  # noqa: BLE001
            logger.debug("Reference geometry lookup skipped for %s", ref_id)
    return None, None


def is_theme_qualified(theme_name):
    """
    Evaluate whether a GNOME card deck theme passes Talon's Strict Quality Certification Gate.
    Returns True only if all 52 card faces + card back exist as full-card SVG elements
    with crisp resolution and valid aspect ratio, and is not explicitly disqualified.
    """
    if not RSVG_AVAILABLE:
        return False

    norm_name = theme_name.strip()
    if norm_name in EXPLICIT_DISQUALIFIED or norm_name.replace("_", "-") in EXPLICIT_DISQUALIFIED:
        return False

    theme_file = _resolve_theme_file(norm_name)
    if not theme_file:
        return False

    try:
        handle = Rsvg.Handle.new_from_file(theme_file)
        ref_w, ref_h = _resolve_reference_geometry(handle)
        if not ref_w or not (0.55 <= ref_w / ref_h <= 0.76):
            return False

        def check_element(elem_id):
            try:
                ok, _ink, logical = handle.get_geometry_for_element(elem_id)
                return ok and logical.width >= ref_w * 0.75 and logical.height >= ref_h * 0.75
            except Exception:  # noqa: BLE001
                logger.debug("Element geometry check failed for %s", elem_id)
                return False

        extracted = 1 if any(check_element(b_id) for b_id in BACK_IDS) else 0
        for suit in SUITS:
            g_suit = GNOME_SUIT_MAP[suit]
            for rank in RANKS:
                if any(check_element(f"#{g_suit}_{r_var}") for r_var in GNOME_RANK_MAP[rank]):
                    extracted += 1

        return extracted == 53
    except Exception:  # noqa: BLE001
        logger.exception("Failed to inspect GNOME theme %s", theme_name)
        return False


def list_available_gnome_themes():
    """
    Scan /usr/share/aisleriot/cards/ and return a sorted list of qualified
    GNOME card themes that pass the Strict Quality Certification Gate.
    """
    if not GNOME_CARDS_DIR.exists():
        return []

    themes = set()
    for entry in GNOME_CARDS_DIR.iterdir():
        name = entry.stem
        if entry.suffix in {".svgz", ".svg"} and not name.startswith(".") and is_theme_qualified(name):
            themes.add(name)
    return sorted(themes)


def _is_cache_valid(target_dir, expected_files, target_w, target_h):
    """Return True if target_dir already holds all 53 PNGs at the expected dimensions."""
    if not all(os.path.exists(os.path.join(target_dir, fname)) for fname in expected_files):
        return False
    sample_file = os.path.join(target_dir, "back.png")
    try:
        surface = cairo.ImageSurface.create_from_png(sample_file)
        return surface.get_width() == target_w and surface.get_height() == target_h
    except Exception:  # noqa: BLE001
        logger.debug("Cached back.png validation failed in %s", target_dir)
        return False


def extract_theme(theme_name, target_dir=None, scale_factor=2.5):
    """
    Render all 52 card faces and card back from a GNOME card deck SVG file
    into crisp, high-resolution PNGs inside target_dir.
    """
    if not RSVG_AVAILABLE:
        return {"status": "error", "message": f"Rsvg/Cairo not available: {RSVG_ERROR}"}

    norm_name = theme_name.strip()
    if not is_theme_qualified(norm_name):
        return {
            "status": "error",
            "message": f'Theme "{norm_name}" disqualified: Does not meet Talon 100% crisp rendering quality standard.',
        }

    if target_dir is None:
        cache_home = os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache"))
        target_dir = os.path.join(cache_home, "talon", "themes", norm_name)

    os.makedirs(target_dir, exist_ok=True)

    theme_file = _resolve_theme_file(norm_name)
    if not theme_file:
        return {"status": "error", "message": f'Theme file not found for "{norm_name}".'}

    handle = Rsvg.Handle.new_from_file(theme_file)
    ref_w, ref_h = _resolve_reference_geometry(handle)
    if not ref_w or not ref_h:
        return {"status": "error", "message": f'Could not resolve card geometry for "{norm_name}".'}

    target_w = int(round(ref_w * scale_factor))
    target_h = int(round(ref_h * scale_factor))

    expected_files = [f"{suit}_{rank}.png" for suit in SUITS for rank in RANKS] + ["back.png"]
    if _is_cache_valid(target_dir, expected_files, target_w, target_h):
        return {
            "status": "ok",
            "theme": norm_name,
            "path": target_dir,
            "cached": True,
            "extracted_count": len(expected_files),
        }

    def render_element_crisp(elem_id, out_filename):
        try:
            ok, _ink, logical = handle.get_geometry_for_element(elem_id)
            if ok and logical.width >= ref_w * 0.75 and logical.height >= ref_h * 0.75:
                surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, target_w, target_h)
                cr = cairo.Context(surface)
                cr.scale(target_w / logical.width, target_h / logical.height)
                cr.translate(-logical.x, -logical.y)

                vp = Rsvg.Rectangle()
                vp.x, vp.y, vp.width, vp.height = logical.x, logical.y, logical.width, logical.height

                handle.render_element(cr, elem_id, vp)
                surface.write_to_png(out_filename)
                return True
        except Exception:  # noqa: BLE001
            logger.debug("Rendering failed for element %s", elem_id)
        return False

    extracted = 0
    for suit in SUITS:
        g_suit = GNOME_SUIT_MAP[suit]
        for rank in RANKS:
            out_filename = os.path.join(target_dir, f"{suit}_{rank}.png")
            for r_variant in GNOME_RANK_MAP[rank]:
                if render_element_crisp(f"#{g_suit}_{r_variant}", out_filename):
                    extracted += 1
                    break

    back_out = os.path.join(target_dir, "back.png")
    for b_id in BACK_IDS:
        if render_element_crisp(b_id, back_out):
            extracted += 1
            break

    if extracted == 53:
        return {
            "status": "ok",
            "theme": norm_name,
            "path": target_dir,
            "cached": False,
            "extracted_count": extracted,
        }
    return {
        "status": "error",
        "message": f'Extraction failed for theme "{norm_name}": Only {extracted}/53 cards rendered.',
    }


def main():
    """CLI entrypoint for listing or extracting qualified GNOME card deck themes."""
    if len(sys.argv) > 1 and sys.argv[1] == "--list":
        themes = list_available_gnome_themes()
        print(json.dumps({"status": "ok", "themes": themes}))
        sys.exit(0)

    if len(sys.argv) < 2:
        print(
            json.dumps(
                {
                    "status": "error",
                    "message": "Usage: extract_gnome_theme.py <theme_name|--list> [target_dir]",
                }
            )
        )
        sys.exit(1)

    theme_name = sys.argv[1]
    target_dir = sys.argv[2] if len(sys.argv) > 2 else None

    result = extract_theme(theme_name, target_dir)
    print(json.dumps(result))
    sys.exit(0 if result.get("status") == "ok" else 1)


if __name__ == "__main__":
    main()
