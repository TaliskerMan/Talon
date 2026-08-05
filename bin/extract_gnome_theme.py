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
    'ace': ['1', 'ace'],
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

BACK_IDS = ['#back', '#card_back', '#card-back', '#slot']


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
    into high-resolution PNGs inside target_dir.
    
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

    # Check if all files already exist
    expected_files = [f'{suit}_{rank}.png' for suit in SUITS for rank in RANKS] + ['back.png']
    all_exist = all(os.path.exists(os.path.join(target_dir, fname)) for fname in expected_files)
    if all_exist:
        return {
            'status': 'ok',
            'theme': theme_name,
            'path': target_dir,
            'cached': True,
            'extracted_count': len(expected_files)
        }

    try:
        handle = Rsvg.Handle.new_from_file(theme_file)
    except Exception as e:
        return {'status': 'error', 'message': f'Failed to parse SVG theme "{theme_file}": {e}'}

    extracted = 0

    # 1. Render 52 card faces
    for suit in SUITS:
        g_suit = GNOME_SUIT_MAP[suit]
        for rank in RANKS:
            possible_ranks = GNOME_RANK_MAP[rank]
            out_filename = os.path.join(target_dir, f'{suit}_{rank}.png')
            
            for r_variant in possible_ranks:
                elem_id = f'#{g_suit}_{r_variant}'
                try:
                    ok, ink, logical = handle.get_geometry_for_element(elem_id)
                    if ok and logical.width > 0 and logical.height > 0:
                        w = int(round(logical.width * scale_factor))
                        h = int(round(logical.height * scale_factor))
                        
                        surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
                        cr = cairo.Context(surface)
                        cr.scale(scale_factor, scale_factor)
                        cr.translate(-logical.x, -logical.y)
                        handle.render_element(cr, elem_id, logical)
                        surface.write_to_png(out_filename)
                        extracted += 1
                        break
                except GLib.GError:
                    pass

    # 2. Render Card Back
    back_out = os.path.join(target_dir, 'back.png')
    for b_id in BACK_IDS:
        try:
            ok, ink, logical = handle.get_geometry_for_element(b_id)
            if ok and logical.width > 0 and logical.height > 0:
                w = int(round(logical.width * scale_factor))
                h = int(round(logical.height * scale_factor))
                
                surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
                cr = cairo.Context(surface)
                cr.scale(scale_factor, scale_factor)
                cr.translate(-logical.x, -logical.y)
                handle.render_element(cr, b_id, logical)
                surface.write_to_png(back_out)
                extracted += 1
                break
        except GLib.GError:
            pass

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
