#!/usr/bin/env python3
"""
GNOME Card Theme Extractor for Talon Solitaire.

This utility parses installed GNOME card deck themes from gnome-cards-data
(typically located in /usr/share/aisleriot/cards/) and renders individual
card faces (52 standard cards + card back) into dynamic high-resolution PNGs.

Extracted PNGs are cached locally in ~/.cache/talon/themes/<theme_name>/ for fast
loading in Flutter/Dart without runtime SVG rasterization overhead.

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
    from gi.repository import Rsvg, GLib
    import cairo
    RSVG_AVAILABLE = True
except Exception as e:
    RSVG_AVAILABLE = False
    RSVG_ERROR = str(e)

try:
    from PIL import Image
    PIL_AVAILABLE = True
except Exception:
    PIL_AVAILABLE = False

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
    'ace': ['1', 'ace', 'a', 'sym_ace', 'ace_sym'],
    'two': ['2'],
    'three': ['3'],
    'four': ['4'],
    'five': ['5'],
    'six': ['6'],
    'seven': ['7'],
    'eight': ['8'],
    'nine': ['9'],
    'ten': ['10'],
    'jack': ['jack', 'j', '11'],
    'queen': ['queen', 'q', '12'],
    'king': ['king', 'k', '13']
}

CARD_REF_IDS = ['#club_1', '#club_ace', '#spade_1', '#heart_1', '#diamond_1', '#slot', '#back', '#card_back', '#card-back']
BACK_IDS = ['#back', '#card_back', '#card-back', '#slot', '#club_1', '#club_ace', '#spade_1', '#red_back', '#blue_back']


def list_available_gnome_themes():
    """
    Scans the system directory /usr/share/aisleriot/cards/ for available GNOME card themes.
    Returns a list of clean theme names (e.g. ['anglo', 'paris', 'clubkarte']).
    """
    cards_dir = pathlib.Path('/usr/share/aisleriot/cards')
    if not cards_dir.exists():
        return []
    
    themes = set()
    for f in cards_dir.iterdir():
        if f.suffix in ['.svgz', '.svg']:
            name = f.stem
            if not name.startswith('.'):
                themes.add(name)
    return sorted(list(themes))


def extract_theme(theme_name, target_dir=None, scale_factor=2.0):
    """
    Renders all 52 card faces and card back from a GNOME card deck SVG file
    into uniform high-resolution PNGs inside target_dir.
    
    :param theme_name: Name of the GNOME theme (e.g. 'anglo', 'paris').
    :param target_dir: Optional custom path. Defaults to ~/.cache/talon/themes/<theme_name>.
    :param scale_factor: Resolution multiplier for crisp dynamic card scaling.
    """
    if not RSVG_AVAILABLE:
        return {'status': 'error', 'message': f'Rsvg/Cairo not available: {RSVG_ERROR}'}

    if target_dir is None:
        cache_home = os.environ.get('XDG_CACHE_HOME', os.path.expanduser('~/.cache'))
        target_dir = os.path.join(cache_home, 'talon', 'themes', theme_name)

    os.makedirs(target_dir, exist_ok=True)

    # Locate source theme file
    base_path = pathlib.Path('/usr/share/aisleriot/cards') / theme_name
    theme_file = None
    if base_path.with_suffix('.svgz').exists():
        theme_file = str(base_path.with_suffix('.svgz'))
    elif base_path.with_suffix('.svg').exists():
        theme_file = str(base_path.with_suffix('.svg'))
    elif pathlib.Path(theme_name).exists():
        theme_file = theme_name
        theme_name = pathlib.Path(theme_name).stem

    if not theme_file:
        return {'status': 'error', 'message': f'GNOME card theme file for "{theme_name}" not found.'}

    try:
        handle = Rsvg.Handle.new_from_file(theme_file)
    except Exception as e:
        return {'status': 'error', 'message': f'Failed to parse SVG theme "{theme_file}": {e}'}

    # 1. Determine reference card dimensions for uniform deck rendering
    # Change Comment: Calculates reference card width and height from card face FIRST to guarantee perfect card scaling across all themes.
    ref_w, ref_h = None, None
    for ref_id in CARD_REF_IDS:
        try:
            ok, ink, logical = handle.get_geometry_for_element(ref_id)
            if ok and logical.width > 10 and 10 < logical.height < 2000:
                ref_w, ref_h = logical.width, logical.height
                break
        except Exception:
            pass

    if not ref_w:
        try:
            dim = handle.get_dimensions()
            ref_w, ref_h = dim.width, dim.height
        except Exception:
            ref_w, ref_h = 150.0, 225.0

    target_w = int(round(ref_w * scale_factor))
    target_h = int(round(ref_h * scale_factor))

    # Check if all expected uniform files already exist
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

    # Change Comment: Enhanced element rendering with exact element scaling and PIL auto-crop for transparent inner SVG padding.
    def render_element_uniform(elem_id, out_filename):
        try:
            ok, ink, logical = handle.get_geometry_for_element(elem_id)
            if ok and logical.width > 2 and logical.height > 2:
                surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, target_w, target_h)
                cr = cairo.Context(surface)
                
                scale_x = target_w / logical.width
                scale_y = target_h / logical.height
                
                cr.scale(scale_x, scale_y)
                cr.translate(-logical.x, -logical.y)

                vp = Rsvg.Rectangle()
                vp.x, vp.y, vp.width, vp.height = logical.x, logical.y, logical.width, logical.height

                handle.render_element(cr, elem_id, vp)
                surface.write_to_png(out_filename)

                if PIL_AVAILABLE:
                    try:
                        with Image.open(out_filename) as img:
                            bbox = img.getbbox()
                            if bbox:
                                bw = bbox[2] - bbox[0]
                                bh = bbox[3] - bbox[1]
                                if bw < target_w * 0.92 or bh < target_h * 0.92:
                                    cropped = img.crop(bbox).resize((target_w, target_h), Image.Resampling.LANCZOS)
                                    cropped.save(out_filename)
                    except Exception:
                        pass
                return True
        except Exception:
            pass
        return False

    # 2. Render 52 card faces uniformly
    for suit in SUITS:
        g_suit = GNOME_SUIT_MAP[suit]
        for rank in RANKS:
            possible_ranks = GNOME_RANK_MAP[rank]
            out_filename = os.path.join(target_dir, f'{suit}_{rank}.png')
            
            for r_variant in possible_ranks:
                elem_id = f'#{g_suit}_{r_variant}'
                if render_element_uniform(elem_id, out_filename):
                    extracted += 1
                    break

    # 3. Render Card Back uniformly
    back_out = os.path.join(target_dir, 'back.png')
    for b_id in BACK_IDS:
        if render_element_uniform(b_id, back_out):
            extracted += 1
            break

    return {
        'status': 'ok',
        'theme': theme_name,
        'path': target_dir,
        'cached': False,
        'extracted_count': extracted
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
