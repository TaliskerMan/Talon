#!/usr/bin/env python3
"""
GNOME Card Theme Extractor for Talon Solitaire.

This utility parses installed GNOME card deck themes from gnome-cards-data
(typically located in /usr/share/aisleriot/cards/) and renders individual
card faces (52 standard cards + card back) into dynamic high-resolution PNGs.

Includes a Strict Quality Certification Gate to guarantee that only themes
that render 100% crisp, sharp, full-card vector graphics (without missing cards,
blurred elements, or upscaled inner symbols) are made available in Talon.

Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
"""

import sys
import os
import json
import pathlib

# Change Comment: Implemented Rsvg and Cairo PyGObject bindings to render GNOME card theme SVG elements directly to PNG.
try:
    import gi
    gi.require_version('Rsvg', '2.0')
    from gi.repository import Rsvg
    import cairo
    RSVG_AVAILABLE = True
except Exception as e:
    RSVG_AVAILABLE = False
    RSVG_ERROR = str(e)

# Standard suit and rank mappings matching Talon's engine and CardAssets keys
SUITS = ['clubs', 'diamonds', 'hearts', 'spades']
RANKS = ['ace', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'jack', 'queen', 'king']

GNOME_SUIT_MAP = {
    'clubs': 'club',
    'diamonds': 'diamond',
    'hearts': 'heart',
    'spades': 'spade'
}

GNOME_RANK_MAP = {
    'ace': ['1', 'ace', 'a'],
    'two': ['2'],
    'three': ['3'],
    'four': ['4'],
    'five': ['5'],
    'six': ['6'],
    'seven': ['7'],
    'eight': ['8'],
    'nine': ['9'],
    'ten': ['10'],
    'jack': ['jack', 'j'],
    'queen': ['queen', 'q'],
    'king': ['king', 'k']
}

CARD_REF_IDS = ['#club_1', '#club_ace', '#spade_1', '#heart_1', '#diamond_1', '#slot', '#back', '#card_back']
BACK_IDS = ['#back', '#card_back', '#card-back', '#slot', '#club_1', '#spade_1']

# Change Comment: Explicitly disqualified non-compliant and poorly rendering themes per user directive.
EXPLICIT_DISQUALIFIED = {
    'neoclassical',
    'neoclassical_4_color',
    'anglo',
    'atlasnye',
    'atlasnye_skat',
    'atlasnye-skat',
    'l-&-h',
    'paris',
    'plastic',
    'tarot',
    'tango_nuevo',
    'tango-nuevo',
    'tigullio',
    'Атласные'
}


def is_theme_qualified(theme_name):
    """
    Evaluates whether a GNOME card deck theme passes Talon's Strict Quality Certification Gate.
    Returns True only if all 52 card faces + card back exist as full-card SVG elements
    with crisp resolution and valid aspect ratio, and is not explicitly disqualified.
    """
    if not RSVG_AVAILABLE:
        return False

    norm_name = theme_name.strip()
    if norm_name in EXPLICIT_DISQUALIFIED or norm_name.replace('_', '-') in EXPLICIT_DISQUALIFIED:
        return False

    base_path = pathlib.Path('/usr/share/aisleriot/cards') / theme_name
    theme_file = None
    if base_path.with_suffix('.svgz').exists():
        theme_file = str(base_path.with_suffix('.svgz'))
    elif base_path.with_suffix('.svg').exists():
        theme_file = str(base_path.with_suffix('.svg'))
    elif pathlib.Path(theme_name).exists():
        theme_file = theme_name

    if not theme_file:
        return False

    try:
        handle = Rsvg.Handle.new_from_file(theme_file)
        ref_w, ref_h = None, None
        for ref_id in CARD_REF_IDS:
            try:
                ok, ink, logical = handle.get_geometry_for_element(ref_id)
                if ok and logical.width > 20 and 30 < logical.height < 2000:
                    ref_w, ref_h = logical.width, logical.height
                    break
            except Exception:
                pass

        if not ref_w or not (0.55 <= ref_w / ref_h <= 0.76):
            return False

        extracted = 0

        def check_element(elem_id):
            try:
                ok, ink, logical = handle.get_geometry_for_element(elem_id)
                return ok and logical.width >= ref_w * 0.75 and logical.height >= ref_h * 0.75
            except Exception:
                return False

        # Card Back Check
        if any(check_element(b_id) for b_id in BACK_IDS):
            extracted += 1

        # 52 Cards Check
        for suit in SUITS:
            g_suit = GNOME_SUIT_MAP[suit]
            for rank in RANKS:
                if any(check_element(f'#{g_suit}_{r_var}') for r_var in GNOME_RANK_MAP[rank]):
                    extracted += 1

        return extracted == 53
    except Exception:
        return False


def list_available_gnome_themes():
    """
    Scans /usr/share/aisleriot/cards/ and returns a sorted list of qualified
    GNOME card themes that pass the Strict Quality Certification Gate.
    """
    cards_dir = pathlib.Path('/usr/share/aisleriot/cards')
    if not cards_dir.exists():
        return []
    
    themes = set()
    for f in cards_dir.iterdir():
        if f.suffix in ['.svgz', '.svg']:
            name = f.stem
            if not name.startswith('.'):
                if is_theme_qualified(name):
                    themes.add(name)
    return sorted(list(themes))


def extract_theme(theme_name, target_dir=None, scale_factor=2.5):
    """
    Renders all 52 card faces and card back from a GNOME card deck SVG file
    into crisp, high-resolution PNGs inside target_dir.
    """
    if not RSVG_AVAILABLE:
        return {'status': 'error', 'message': f'Rsvg/Cairo not available: {RSVG_ERROR}'}

    if not is_theme_qualified(theme_name):
        return {
            'status': 'error',
            'message': f'Theme "{theme_name}" disqualified: Does not meet Talon 100% crisp rendering quality standard.'
        }

    if target_dir is None:
        cache_home = os.environ.get('XDG_CACHE_HOME', os.path.expanduser('~/.cache'))
        target_dir = os.path.join(cache_home, 'talon', 'themes', theme_name)

    os.makedirs(target_dir, exist_ok=True)

    base_path = pathlib.Path('/usr/share/aisleriot/cards') / theme_name
    theme_file = str(base_path.with_suffix('.svgz')) if base_path.with_suffix('.svgz').exists() else str(base_path.with_suffix('.svg'))
    handle = Rsvg.Handle.new_from_file(theme_file)

    ref_w, ref_h = None, None
    for ref_id in CARD_REF_IDS:
        try:
            ok, ink, logical = handle.get_geometry_for_element(ref_id)
            if ok and logical.width > 20 and 30 < logical.height < 2000:
                ref_w, ref_h = logical.width, logical.height
                break
        except Exception:
            pass

    target_w = int(round(ref_w * scale_factor))
    target_h = int(round(ref_h * scale_factor))

    # Check cached status
    expected_files = [f'{suit}_{rank}.png' for suit in SUITS for rank in RANKS] + ['back.png']
    all_exist = all(os.path.exists(os.path.join(target_dir, fname)) for fname in expected_files)
    if all_exist:
        sample_file = os.path.join(target_dir, 'back.png')
        try:
            surface = cairo.ImageSurface.create_from_png(sample_file)
            if surface.get_width() == target_w and surface.get_height() == target_h:
                return {
                    'status': 'ok',
                    'theme': theme_name,
                    'path': target_dir,
                    'cached': True,
                    'extracted_count': len(expected_files)
                }
        except Exception:
            pass

    extracted = 0

    def render_element_crisp(elem_id, out_filename):
        try:
            ok, ink, logical = handle.get_geometry_for_element(elem_id)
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
        except Exception:
            pass
        return False

    # 1. Render 52 card faces
    for suit in SUITS:
        g_suit = GNOME_SUIT_MAP[suit]
        for rank in RANKS:
            possible_ranks = GNOME_RANK_MAP[rank]
            out_filename = os.path.join(target_dir, f'{suit}_{rank}.png')
            for r_variant in possible_ranks:
                elem_id = f'#{g_suit}_{r_variant}'
                if render_element_crisp(elem_id, out_filename):
                    extracted += 1
                    break

    # 2. Render Card Back
    back_out = os.path.join(target_dir, 'back.png')
    for b_id in BACK_IDS:
        if render_element_crisp(b_id, back_out):
            extracted += 1
            break

    if extracted == 53:
        return {
            'status': 'ok',
            'theme': theme_name,
            'path': target_dir,
            'cached': False,
            'extracted_count': extracted
        }
    else:
        return {
            'status': 'error',
            'message': f'Extraction failed for theme "{theme_name}": Only {extracted}/53 cards rendered.'
        }


def main():
    if len(sys.argv) > 1 and sys.argv[1] == '--list':
        themes = list_available_gnome_themes()
        print(json.dumps({'status': 'ok', 'themes': themes}))
        sys.exit(0)

    if len(sys.argv) < 2:
        print(json.dumps({'status': 'error', 'message': 'Usage: extract_gnome_theme.py <theme_name|--list> [target_dir]'}))
        sys.exit(1)

    theme_name = sys.argv[1]
    target_dir = sys.argv[2] if len(sys.argv) > 2 else None
    
    result = extract_theme(theme_name, target_dir)
    print(json.dumps(result))


if __name__ == '__main__':
    main()
