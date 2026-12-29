"""Shared Liquid Glass design tokens, cached QPixmap glass painters, vector glyphs, and helpers for TahoeOS 26 PyQt6 apps."""
from __future__ import annotations

import json
import math
import os
import subprocess
import threading
from pathlib import Path
from typing import Callable, Dict

from PyQt6.QtCore import QPointF, QRectF, Qt, QSize
from PyQt6.QtGui import (
    QBrush,
    QColor,
    QFont,
    QLinearGradient,
    QPainter,
    QPainterPath,
    QPen,
    QPixmap,
    QPolygonF,
    QRadialGradient,
)
from PyQt6.QtWidgets import QWidget

CONFIG_DIR = Path.home() / ".config" / "tahoe"
CACHE_DIR = Path.home() / ".cache" / "tahoe"
STATE_FILE = CONFIG_DIR / "state.json"

ASSETS_DIR = Path("/usr/share/tahoe-assets")
WALLPAPER_LIGHT = ASSETS_DIR / "tahoe-26-light-wave.png"
WALLPAPER_LIGHT_1080 = ASSETS_DIR / "tahoe-26-light-wave-1080p.png"
WALLPAPER_DARK = ASSETS_DIR / "tahoe-26-dark-wave.png"
WALLPAPER_DARK_1080 = ASSETS_DIR / "tahoe-26-dark-wave-1080p.png"
PHOTO_MOUNTAIN = ASSETS_DIR / "tahoe-photo-mountain.png"
MENU_EMBLEM = ASSETS_DIR / "tahoe-menu-emblem.svg"
MENU_EMBLEM_DARK = ASSETS_DIR / "tahoe-menu-emblem-dark.svg"
FOLDERS_DIR = ASSETS_DIR / "folders"

DEFAULT_CONTROL_CENTER_LAYOUT = {
    "show_now_playing": True,
    "show_focus": True,
    "show_stage_manager": True,
    "show_mirroring": True,
    "show_display": True,
    "show_sound": True,
    "quick_toggles": ["theme", "calc", "timer", "capture"],
    "show_empty_slots": True,
}

DEFAULT_STATE = {
    "mode": "light",          # Legacy alias kept in sync with "theme"
    "theme": "light",         # "light" (Azure Liquid Glass default matching Image 2) or "dark"
    "tint": "default",        # Legacy alias kept in sync with "icon_tint"
    "icon_tint": "default",   # default, dark, clear, blue, purple, red, orange, yellow, green, grey
    "glass_mode": "smooth_vm",  # "smooth_vm" (cached QPixmap glass, VM-safe) or "full_gpu"
    "accent": "#007AFF",
    "focus": False,
    "focus_label": "Personal",
    "airdrop": True,
    "stage_manager": False,
    "mirroring": False,
    "city": "San Francisco",
    "widget_photo": str(PHOTO_MOUNTAIN),
    "dock_size": 58,
    "control_center_edit": False,
    "control_center_layout": dict(DEFAULT_CONTROL_CENTER_LAYOUT),
}

# Pre-rendered glass surface cache (huge smoothness win on VirtualBox!)
_SURFACE_CACHE: Dict[tuple, QPixmap] = {}
_CACHE_MAX_ENTRIES = 160


def clear_surface_cache() -> None:
    _SURFACE_CACHE.clear()


def _normalize_mode(val: str | None) -> str:
    if not val:
        return "light"
    v = str(val).strip().lower()
    return "dark" if v == "dark" else "light"


def load_state() -> Dict:
    data = dict(DEFAULT_STATE)
    data["control_center_layout"] = dict(DEFAULT_CONTROL_CENTER_LAYOUT)
    try:
        if STATE_FILE.exists():
            raw = json.loads(STATE_FILE.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                # Sync legacy/new alias keys cleanly
                if "theme" in raw and "mode" not in raw:
                    raw["mode"] = raw["theme"]
                elif "mode" in raw and "theme" not in raw:
                    raw["theme"] = raw["mode"]
                if "icon_tint" in raw and "tint" not in raw:
                    raw["tint"] = raw["icon_tint"]
                elif "tint" in raw and "icon_tint" not in raw:
                    raw["icon_tint"] = raw["tint"]
                layout_raw = raw.pop("control_center_layout", None)
                data.update(raw)
                if isinstance(layout_raw, dict):
                    merged = dict(DEFAULT_CONTROL_CENTER_LAYOUT)
                    merged.update(layout_raw)
                    data["control_center_layout"] = merged
    except Exception:
        pass
    data["mode"] = _normalize_mode(data.get("theme") or data.get("mode"))
    data["theme"] = data["mode"]
    return data


def save_state(updates: Dict) -> Dict:
    data = load_state()
    u = dict(updates)
    if "theme" in u:
        m = _normalize_mode(u["theme"])
        u["theme"] = m
        u["mode"] = m
    elif "mode" in u:
        m = _normalize_mode(u["mode"])
        u["mode"] = m
        u["theme"] = m
    if "icon_tint" in u:
        u["tint"] = u["icon_tint"]
    elif "tint" in u:
        u["icon_tint"] = u["tint"]
    if "control_center_layout" in u and isinstance(u["control_center_layout"], dict):
        merged = dict(data.get("control_center_layout", DEFAULT_CONTROL_CENTER_LAYOUT))
        merged.update(u["control_center_layout"])
        u["control_center_layout"] = merged
    data.update(u)
    try:
        CONFIG_DIR.mkdir(parents=True, exist_ok=True)
        tmp = STATE_FILE.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, indent=2), encoding="utf-8")
        tmp.replace(STATE_FILE)
    except Exception:
        pass
    return data


def current_mode(mode: str | None = None) -> str:
    if mode:
        return _normalize_mode(mode)
    return _normalize_mode(load_state().get("theme", "light"))


def run_cmd(cmd: list[str], timeout: float = 2.0) -> str:
    try:
        res = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return (res.stdout or "").strip()
    except Exception:
        return ""


def run_cmd_async(cmd: list[str], timeout: float = 3.0, on_done: Callable[[str], None] | None = None) -> None:
    def _worker() -> None:
        out = run_cmd(cmd, timeout=timeout)
        if on_done:
            try:
                on_done(out)
            except Exception:
                pass
    threading.Thread(target=_worker, daemon=True).start()


def launch_detached(cmd: list[str]) -> None:
    try:
        subprocess.Popen(
            cmd,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except Exception:
        pass


def palette(mode: str | None = None) -> Dict[str, str]:
    m = current_mode(mode)
    if m == "dark":
        return {
            "mode": "dark",
            "glass_bg": "rgba(18, 28, 48, 192)",
            "glass_card": "rgba(255, 255, 255, 24)",
            "glass_card_hover": "rgba(255, 255, 255, 42)",
            "glass_border": "rgba(255, 255, 255, 86)",
            "glass_inner": "rgba(255, 255, 255, 40)",
            "text": "#F5F8FF",
            "text_muted": "rgba(232, 240, 255, 190)",
            "accent": "#0A84FF",
            "accent_soft": "rgba(10, 132, 255, 232)",
            "input_bg": "rgba(255, 255, 255, 26)",
            "pill_off": "rgba(255, 255, 255, 30)",
            "pill_on": "#0A84FF",
            "pill_on_text": "#FFFFFF",
            "slider_track": "rgba(255, 255, 255, 46)",
            "danger": "#FF453A",
            "drawer_bg": "rgba(24, 38, 66, 200)",
        }
    return {
        "mode": "light",
        "glass_bg": "rgba(232, 244, 255, 212)",
        "glass_card": "rgba(255, 255, 255, 138)",
        "glass_card_hover": "rgba(255, 255, 255, 186)",
        "glass_border": "rgba(255, 255, 255, 210)",
        "glass_inner": "rgba(255, 255, 255, 165)",
        "text": "#0F172A",
        "text_muted": "rgba(15, 23, 42, 168)",
        "accent": "#007AFF",
        "accent_soft": "rgba(0, 122, 255, 236)",
        "input_bg": "rgba(255, 255, 255, 182)",
        "pill_off": "rgba(255, 255, 255, 128)",
        "pill_on": "#007AFF",
        "pill_on_text": "#FFFFFF",
        "slider_track": "rgba(15, 23, 42, 34)",
        "danger": "#FF3B30",
        "drawer_bg": "rgba(164, 204, 238, 198)",
    }


def font_family() -> str:
    return "Inter"


def ui_font(size: int = 10, weight: QFont.Weight = QFont.Weight.Normal) -> QFont:
    f = QFont(font_family(), size)
    f.setStyleHint(QFont.StyleHint.SansSerif)
    f.setWeight(weight)
    return f


def base_qss(mode: str | None = None) -> str:
    p = palette(mode)
    return f"""
    QWidget {{
        font-family: "Inter", "SF Pro Display", "Noto Sans", "Segoe UI", sans-serif;
        color: {p['text']};
        font-size: 13px;
    }}
    QFrame#GlassRoot {{
        background-color: {p['glass_bg']};
        border: 1.5px solid {p['glass_border']};
        border-radius: 24px;
    }}
    QFrame#GlassCard {{
        background-color: {p['glass_card']};
        border: 1px solid {p['glass_inner']};
        border-radius: 18px;
    }}
    QFrame#GlassCard:hover {{
        background-color: {p['glass_card_hover']};
    }}
    QPushButton#PillBtn {{
        background-color: {p['pill_off']};
        border: 1px solid {p['glass_inner']};
        border-radius: 18px;
        padding: 7px 14px;
        font-weight: 600;
        color: {p['text']};
    }}
    QPushButton#PillBtn:hover {{
        background-color: {p['glass_card_hover']};
    }}
    QPushButton#PillBtn[active="true"] {{
        background-color: {p['pill_on']};
        border: 1px solid rgba(255, 255, 255, 165);
        color: {p['pill_on_text']};
    }}
    QPushButton#CircleBtn {{
        background-color: {p['pill_off']};
        border: 1px solid {p['glass_inner']};
        border-radius: 20px;
        font-size: 14px;
        font-weight: 600;
        color: {p['text']};
    }}
    QPushButton#CircleBtn:hover {{
        background-color: {p['glass_card_hover']};
    }}
    QPushButton#CircleBtn[active="true"] {{
        background-color: {p['pill_on']};
        border: 1px solid rgba(255, 255, 255, 175);
        color: {p['pill_on_text']};
    }}
    QLineEdit, QTextEdit {{
        background-color: {p['input_bg']};
        border: 1px solid {p['glass_border']};
        border-radius: 16px;
        padding: 8px 12px;
        color: {p['text']};
        selection-background-color: {p['accent']};
        selection-color: white;
    }}
    QSlider::groove:horizontal {{
        height: 16px;
        border-radius: 8px;
        background: {p['slider_track']};
    }}
    QSlider::sub-page:horizontal {{
        height: 16px;
        border-radius: 8px;
        background: {p['accent_soft']};
    }}
    QSlider::handle:horizontal {{
        width: 28px;
        height: 18px;
        margin: -1px 0;
        border-radius: 9px;
        background: #FFFFFF;
        border: 1px solid rgba(0, 0, 0, 26);
    }}
    QScrollBar:vertical {{
        width: 6px;
        background: transparent;
        margin: 4px 0;
    }}
    QScrollBar::handle:vertical {{
        background: rgba(100, 120, 150, 105);
        border-radius: 3px;
        min-height: 24px;
    }}
    QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {{
        height: 0px;
    }}
    QListWidget {{
        background: transparent;
        border: none;
        outline: none;
    }}
    QListWidget::item {{
        padding: 8px 12px;
        border-radius: 12px;
        margin: 2px 0;
    }}
    QListWidget::item:selected {{
        background-color: {p['accent_soft']};
        color: #FFFFFF;
    }}
    QListWidget::item:hover:!selected {{
        background-color: {p['glass_card_hover']};
    }}
    QToolTip {{
        background-color: rgba(24, 38, 62, 232);
        color: #FFFFFF;
        border: 1px solid rgba(255, 255, 255, 110);
        border-radius: 8px;
        padding: 4px 8px;
        font-size: 11px;
    }}
    """


def apply_shadow(widget: QWidget, blur: int = 34, y: int = 12, alpha: int = 75) -> None:
    """No-op fast-path by default in VirtualBox/Smooth VM mode.

    QGraphicsDropShadowEffect triggers expensive software readbacks on CPU.
    TahoeOS paints soft shadows directly into cached QPixmap glass surfaces instead.
    """
    _ = (widget, blur, y, alpha)


def apply_overlay_flags(widget: QWidget, layer: str = "top", accepts_focus: bool = True) -> None:
    """Apply VirtualBox-safe frameless translucent window flags across Wayland & X11."""
    flags = Qt.WindowType.FramelessWindowHint | Qt.WindowType.Tool
    if layer == "bottom":
        flags |= Qt.WindowType.WindowStaysOnBottomHint
    elif layer == "top":
        flags |= Qt.WindowType.WindowStaysOnTopHint
    elif layer == "popup":
        flags |= Qt.WindowType.WindowStaysOnTopHint
    if not accepts_focus:
        flags |= Qt.WindowType.WindowDoesNotAcceptFocus
    widget.setWindowFlags(flags)
    widget.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
    widget.setAttribute(Qt.WidgetAttribute.WA_NoSystemBackground, True)


def set_prop(widget: QWidget, name: str, value) -> None:
    widget.setProperty(name, value)
    widget.style().unpolish(widget)
    widget.style().polish(widget)
    widget.update()


def is_offscreen() -> bool:
    return os.environ.get("QT_QPA_PLATFORM", "").lower() in ("offscreen", "minimal")


def ensure_overlay_platform() -> None:
    """Use XWayland (xcb) on Wayland sessions so frameless overlays honour exact move(x, y) placement.

    Preserves explicit QT_QPA_PLATFORM (e.g. offscreen, minimal, xcb).
    """
    if os.environ.get("QT_QPA_PLATFORM"):
        return
    session = os.environ.get("XDG_SESSION_TYPE", "").lower()
    if session == "wayland" and os.environ.get("DISPLAY"):
        os.environ["QT_QPA_PLATFORM"] = "xcb"


def get_screen_bounds(widget: QWidget | None = None) -> tuple[int, int, int, int]:
    """Return reliable (left, top, width, height) for the active screen under XWayland/X11/Wayland."""
    import re
    from PyQt6.QtGui import QCursor, QGuiApplication

    screen = None
    try:
        screen = QGuiApplication.screenAt(QCursor.pos())
    except Exception:
        pass
    if screen is None and widget is not None:
        try:
            screen = widget.screen()
        except Exception:
            pass
    if screen is None:
        screen = QGuiApplication.primaryScreen()

    left, top, sw, sh = 0, 0, 1280, 800
    if screen is not None:
        geo = screen.availableGeometry()
        if 320 <= geo.width() <= 7680 and 240 <= geo.height() <= 4320:
            left, top, sw, sh = geo.left(), geo.top(), geo.width(), geo.height()
        else:
            full = screen.geometry()
            if 320 <= full.width() <= 7680 and 240 <= full.height() <= 4320:
                left, top, sw, sh = full.left(), full.top(), full.width(), full.height()

    # XWayland safety fallback: verify against xrandr --current if screen looks suspiciously huge/zero
    if not is_offscreen() and os.environ.get("DISPLAY"):
        xr = run_cmd(["xrandr", "--current"], timeout=1.0)
        if xr:
            m = re.search(r"connected\s+(?:primary\s+)?(\d+)x(\d+)\+(\d+)\+(\d+)", xr)
            if m:
                xw, xh, xx, xy = int(m.group(1)), int(m.group(2)), int(m.group(3)), int(m.group(4))
                if xw >= 320 and xh >= 240 and (sw > xw or sh > xh or left < xx or left >= xx + xw):
                    left, top, sw, sh = xx, xy, xw, xh
    return left, top, sw, sh


def place_window(
    widget: QWidget,
    anchor: str,
    margin_x: int = 16,
    margin_y: int = 12,
    top_bar_min: int = 40,
) -> tuple[int, int]:
    """Position a frameless overlay deterministically inside the active screen bounds."""
    left, top, sw, sh = get_screen_bounds(widget)
    eff_top = max(top + margin_y, top_bar_min)
    w = max(1, widget.width())
    h = max(1, widget.height())

    if anchor == "top_left":
        x = left + margin_x
        y = eff_top
    elif anchor == "top_right":
        x = left + sw - w - margin_x
        y = eff_top
    elif anchor == "top_center":
        x = left + (sw - w) // 2
        y = max(top + 8, margin_y)
    elif anchor == "upper_center":
        x = left + (sw - w) // 2
        y = max(eff_top, top + int(sh * 0.16))
    elif anchor == "game_hud":
        x = left + sw - w - margin_x
        y = max(eff_top + 16, top + 56)
    else:  # center
        x = left + (sw - w) // 2
        y = top + (sh - h) // 2

    # Clamp strictly inside screen so a window can NEVER land offscreen (e.g. x=1922 on 1280x800)
    x = max(left, min(x, left + max(0, sw - w)))
    y = max(top, min(y, top + max(0, sh - h)))
    widget.move(int(x), int(y))
    return int(x), int(y)


def skip_taskbar(widget: QWidget) -> None:
    """Ask X11/XWayland WM to exclude overlay window from taskbar/dock and pager.

    Uses wmctrl `-b add,...` so existing _NET_WM_STATE_ABOVE/_BELOW stacking flags are preserved.
    """
    if is_offscreen() or not os.environ.get("DISPLAY"):
        return
    try:
        wid = int(widget.winId())
        if wid <= 0:
            return
        run_cmd_async([
            "wmctrl", "-i", "-r", hex(wid),
            "-b", "add,skip_taskbar,skip_pager",
        ], timeout=1.5)
    except Exception:
        pass


# ---------------------------------------------------------------------------
# Cached Liquid Glass QPixmap Renderer (60fps on VirtualBox VMSVGA!)
# ---------------------------------------------------------------------------

def render_glass_pixmap(
    w: int,
    h: int,
    radius: float = 24.0,
    top_color: QColor | None = None,
    bottom_color: QColor | None = None,
    border_top: QColor | None = None,
    border_bottom: QColor | None = None,
    sheen_alpha: int = 44,
    shadow_pad: int = 0,
    shadow_alpha: int = 48,
    dpr: float = 1.0,
) -> QPixmap:
    """Paint and cache a crisp Liquid Glass rounded surface with specular rim & optional soft shadow."""
    tc = top_color or QColor(255, 255, 255, 195)
    bc = bottom_color or QColor(225, 240, 255, 165)
    bt = border_top or QColor(255, 255, 255, 215)
    bb = border_bottom or QColor(255, 255, 255, 95)

    key = (
        w, h, round(radius, 1),
        tc.rgba(), bc.rgba(), bt.rgba(), bb.rgba(),
        sheen_alpha, shadow_pad, shadow_alpha, round(dpr, 2),
    )
    cached = _SURFACE_CACHE.get(key)
    if cached is not None:
        return cached

    if len(_SURFACE_CACHE) >= _CACHE_MAX_ENTRIES:
        _SURFACE_CACHE.clear()

    total_w = w + shadow_pad * 2
    total_h = h + shadow_pad * 2
    pm = QPixmap(max(1, int(total_w * dpr)), max(1, int(total_h * dpr)))
    pm.setDevicePixelRatio(dpr)
    pm.fill(Qt.GlobalColor.transparent)

    p = QPainter(pm)
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
    p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, True)

    rect = QRectF(shadow_pad + 0.75, shadow_pad + 0.75, w - 1.5, h - 1.5)
    r = min(radius, rect.width() / 2.0, rect.height() / 2.0)

    # Soft multi-ring drop shadow baked into the cached pixmap (zero runtime CPU cost!)
    if shadow_pad > 0 and shadow_alpha > 0:
        steps = min(5, max(2, shadow_pad // 3))
        for i in range(steps, 0, -1):
            frac = i / steps
            spread = shadow_pad * frac * 0.72
            y_off = shadow_pad * frac * 0.28
            alpha = int(shadow_alpha * ((1.0 - frac * 0.78) ** 1.6) / steps * 2.1)
            sr = rect.adjusted(-spread, -spread + y_off, spread, spread + y_off)
            sp = QPainterPath()
            sp.addRoundedRect(sr, r + spread * 0.65, r + spread * 0.65)
            p.fillPath(sp, QColor(4, 22, 58, max(2, min(80, alpha))))

    path = QPainterPath()
    path.addRoundedRect(rect, r, r)

    # Main translucent glass fill gradient
    grad = QLinearGradient(rect.topLeft(), rect.bottomRight())
    grad.setColorAt(0.0, tc)
    grad.setColorAt(1.0, bc)
    p.fillPath(path, grad)

    # Subtle upper-left specular liquid sheen
    if sheen_alpha > 0:
        p.save()
        p.setClipPath(path)
        sheen = QLinearGradient(rect.topLeft(), QPointF(rect.left(), rect.top() + rect.height() * 0.52))
        sheen.setColorAt(0.0, QColor(255, 255, 255, sheen_alpha))
        sheen.setColorAt(1.0, QColor(255, 255, 255, 0))
        p.fillRect(rect, sheen)
        # Inner curved highlight glow at top edge
        glow = QRadialGradient(QPointF(rect.center().x(), rect.top() - rect.height() * 0.15), rect.width() * 0.68)
        glow.setColorAt(0.0, QColor(255, 255, 255, int(sheen_alpha * 0.85)))
        glow.setColorAt(1.0, QColor(255, 255, 255, 0))
        p.fillRect(rect, glow)
        p.restore()

    # Crisp specular glass border
    bgrad = QLinearGradient(rect.topLeft(), rect.bottomRight())
    bgrad.setColorAt(0.0, bt)
    bgrad.setColorAt(0.5, QColor(bt.red(), bt.green(), bt.blue(), (bt.alpha() + bb.alpha()) // 2))
    bgrad.setColorAt(1.0, bb)
    p.setPen(QPen(QBrush(bgrad), 1.25))
    p.setBrush(Qt.BrushStyle.NoBrush)
    p.drawPath(path)

    p.end()
    _SURFACE_CACHE[key] = pm
    return pm


def draw_rounded_pixmap(p: QPainter, target: QRectF, pix: QPixmap, radius: float) -> None:
    if pix.isNull():
        return
    p.save()
    clip = QPainterPath()
    clip.addRoundedRect(target, radius, radius)
    p.setClipPath(clip)
    scaled = pix.scaled(
        int(max(1, target.width())),
        int(max(1, target.height())),
        Qt.AspectRatioMode.KeepAspectRatioByExpanding,
        Qt.TransformationMode.SmoothTransformation,
    )
    sx = (scaled.width() - target.width()) / 2.0
    sy = (scaled.height() - target.height()) / 2.0
    p.drawPixmap(target.topLeft() - QPointF(sx, sy), scaled)
    p.restore()


# ---------------------------------------------------------------------------
# Crisp Painted Vector Glyphs (ZERO font/glyph-missing tofu issues!)
# ---------------------------------------------------------------------------

def draw_glyph(p: QPainter, kind: str, rect: QRectF, color: QColor, stroke: float = 1.9) -> None:
    p.save()
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
    cx, cy = rect.center().x(), rect.center().y()
    s = min(rect.width(), rect.height())
    u = s / 24.0
    pen = QPen(color, max(1.0, stroke * u / 1.0), Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin)
    p.setPen(pen)
    p.setBrush(Qt.BrushStyle.NoBrush)

    if kind == "wifi":
        # 3 clean arcs + dot
        for r_u, start, span in [(8.5, 45, 90), (5.5, 45, 90), (2.6, 45, 90)]:
            r = r_u * u
            ar = QRectF(cx - r, cy + 4.5 * u - r, r * 2, r * 2)
            p.drawArc(ar, start * 16, span * 16)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawEllipse(QPointF(cx, cy + 5.2 * u), 1.65 * u, 1.65 * u)

    elif kind == "bluetooth":
        path = QPainterPath()
        path.moveTo(cx - 3.6 * u, cy - 3.8 * u)
        path.lineTo(cx + 4.0 * u, cy + 3.6 * u)
        path.lineTo(cx, cy + 7.5 * u)
        path.lineTo(cx, cy - 7.5 * u)
        path.lineTo(cx + 4.0 * u, cy - 3.6 * u)
        path.lineTo(cx - 3.6 * u, cy + 3.8 * u)
        p.drawPath(path)

    elif kind == "airdrop":
        for r_u in (7.5, 4.9, 2.3):
            r = r_u * u
            ar = QRectF(cx - r, cy - r, r * 2, r * 2)
            p.drawArc(ar, -42 * 16, 264 * 16)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawEllipse(QPointF(cx, cy + 1.0 * u), 1.35 * u, 1.35 * u)

    elif kind == "focus_person":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawEllipse(QPointF(cx, cy - 3.2 * u), 3.0 * u, 3.0 * u)
        body = QPainterPath()
        body.moveTo(cx - 5.5 * u, cy + 6.4 * u)
        body.quadTo(cx - 5.0 * u, cy + 0.8 * u, cx, cy + 0.8 * u)
        body.quadTo(cx + 5.0 * u, cy + 0.8 * u, cx + 5.5 * u, cy + 6.4 * u)
        body.closeSubpath()
        p.drawPath(body)

    elif kind == "moon":
        m = QPainterPath()
        outer = QPainterPath()
        outer.addEllipse(QPointF(cx, cy), 6.8 * u, 6.8 * u)
        cut = QPainterPath()
        cut.addEllipse(QPointF(cx + 3.2 * u, cy - 2.6 * u), 5.6 * u, 5.6 * u)
        m = outer.subtracted(cut)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawPath(m)

    elif kind == "sun":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawEllipse(QPointF(cx, cy), 4.4 * u, 4.4 * u)
        p.setPen(pen)
        for i in range(8):
            ang = i * math.pi / 4.0
            p.drawLine(
                QPointF(cx + math.cos(ang) * 6.5 * u, cy + math.sin(ang) * 6.5 * u),
                QPointF(cx + math.cos(ang) * 8.6 * u, cy + math.sin(ang) * 8.6 * u),
            )

    elif kind == "sun_filled":
        p.setPen(Qt.PenStyle.NoPen)
        g = QRadialGradient(QPointF(cx - 1.5 * u, cy - 1.5 * u), 7.5 * u)
        g.setColorAt(0.0, QColor("#FFF275"))
        g.setColorAt(0.7, QColor("#FFD60A"))
        g.setColorAt(1.0, QColor("#FF9F0A"))
        p.setBrush(g)
        p.drawEllipse(QPointF(cx, cy), 6.2 * u, 6.2 * u)

    elif kind == "wind":
        p.drawLine(QPointF(cx - 6.8 * u, cy - 2.2 * u), QPointF(cx + 4.0 * u, cy - 2.2 * u))
        p.drawArc(QRectF(cx + 1.8 * u, cy - 6.2 * u, 4.2 * u, 4.0 * u), -90 * 16, 210 * 16)
        p.drawLine(QPointF(cx - 6.8 * u, cy + 1.6 * u), QPointF(cx + 6.0 * u, cy + 1.6 * u))
        p.drawLine(QPointF(cx - 4.2 * u, cy + 5.2 * u), QPointF(cx + 2.6 * u, cy + 5.2 * u))
        p.drawArc(QRectF(cx + 0.8 * u, cy + 5.2 * u, 3.6 * u, 3.4 * u), -110 * 16, 200 * 16)

    elif kind == "cloud":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawEllipse(QPointF(cx - 3.6 * u, cy + 1.0 * u), 3.6 * u, 3.2 * u)
        p.drawEllipse(QPointF(cx + 0.2 * u, cy - 1.8 * u), 4.6 * u, 4.2 * u)
        p.drawEllipse(QPointF(cx + 4.0 * u, cy + 1.2 * u), 3.3 * u, 2.9 * u)
        p.drawRoundedRect(QRectF(cx - 6.8 * u, cy + 0.6 * u, 13.8 * u, 3.8 * u), 2.0 * u, 2.0 * u)

    elif kind == "rain":
        draw_glyph(p, "cloud", rect.adjusted(0, -2.2 * u, 0, -2.2 * u), color, stroke)
        p.setPen(pen)
        for dx in (-3.2, 0.2, 3.4):
            p.drawLine(QPointF(cx + dx * u, cy + 4.5 * u), QPointF(cx + (dx - 1.0) * u, cy + 7.2 * u))

    elif kind == "stage_manager":
        # Left stacked pill bars + main right window
        for dy in (-4.4, 0.0, 4.4):
            p.drawRoundedRect(QRectF(cx - 7.6 * u, cy + dy * u - 1.3 * u, 3.0 * u, 2.6 * u), 0.9 * u, 0.9 * u)
        p.drawRoundedRect(QRectF(cx - 2.4 * u, cy - 5.8 * u, 9.8 * u, 11.6 * u), 2.2 * u, 2.2 * u)

    elif kind == "mirroring":
        p.drawRoundedRect(QRectF(cx - 7.2 * u, cy - 5.6 * u, 10.6 * u, 8.2 * u), 1.8 * u, 1.8 * u)
        p.drawRoundedRect(QRectF(cx - 2.8 * u, cy - 2.0 * u, 10.0 * u, 7.6 * u), 1.8 * u, 1.8 * u)

    elif kind == "prev":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        for ox in (-5.0, 0.8):
            tri = QPainterPath()
            tri.moveTo(cx + ox * u, cy)
            tri.lineTo(cx + (ox + 5.6) * u, cy - 4.2 * u)
            tri.lineTo(cx + (ox + 5.6) * u, cy + 4.2 * u)
            tri.closeSubpath()
            p.drawPath(tri)

    elif kind == "next":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        for ox in (-5.6, 0.2):
            tri = QPainterPath()
            tri.moveTo(cx + (ox + 5.6) * u, cy)
            tri.lineTo(cx + ox * u, cy - 4.2 * u)
            tri.lineTo(cx + ox * u, cy + 4.2 * u)
            tri.closeSubpath()
            p.drawPath(tri)

    elif kind == "play":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        tri = QPainterPath()
        tri.moveTo(cx - 3.8 * u, cy - 5.8 * u)
        tri.lineTo(cx + 6.0 * u, cy)
        tri.lineTo(cx - 3.8 * u, cy + 5.8 * u)
        tri.closeSubpath()
        p.drawPath(tri)

    elif kind == "pause":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawRoundedRect(QRectF(cx - 4.6 * u, cy - 5.4 * u, 3.2 * u, 10.8 * u), 1.1 * u, 1.1 * u)
        p.drawRoundedRect(QRectF(cx + 1.4 * u, cy - 5.4 * u, 3.2 * u, 10.8 * u), 1.1 * u, 1.1 * u)

    elif kind == "speaker_low":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        sp = QPainterPath()
        sp.moveTo(cx - 3.6 * u, cy - 2.6 * u)
        sp.lineTo(cx - 1.2 * u, cy - 2.6 * u)
        sp.lineTo(cx + 2.4 * u, cy - 5.8 * u)
        sp.lineTo(cx + 2.4 * u, cy + 5.8 * u)
        sp.lineTo(cx - 1.2 * u, cy + 2.6 * u)
        sp.lineTo(cx - 3.6 * u, cy + 2.6 * u)
        sp.closeSubpath()
        p.drawPath(sp)

    elif kind == "speaker_high":
        draw_glyph(p, "speaker_low", rect.adjusted(-2 * u, 0, -2 * u, 0), color, stroke)
        p.setPen(pen)
        p.drawArc(QRectF(cx - 0.5 * u, cy - 3.2 * u, 4.4 * u, 6.4 * u), -52 * 16, 104 * 16)
        p.drawArc(QRectF(cx - 1.8 * u, cy - 5.6 * u, 8.2 * u, 11.2 * u), -52 * 16, 104 * 16)

    elif kind == "airplay":
        p.drawArc(QRectF(cx - 7.0 * u, cy - 5.6 * u, 14.0 * u, 11.2 * u), -52 * 16, 284 * 16)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        tri = QPainterPath()
        tri.moveTo(cx, cy + 1.2 * u)
        tri.lineTo(cx - 4.4 * u, cy + 6.4 * u)
        tri.lineTo(cx + 4.4 * u, cy + 6.4 * u)
        tri.closeSubpath()
        p.drawPath(tri)

    elif kind == "contrast":
        p.drawEllipse(QPointF(cx, cy), 6.8 * u, 6.8 * u)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawPie(QRectF(cx - 6.8 * u, cy - 6.8 * u, 13.6 * u, 13.6 * u), 90 * 16, 180 * 16)

    elif kind == "calculator":
        p.drawRoundedRect(QRectF(cx - 5.8 * u, cy - 7.2 * u, 11.6 * u, 14.4 * u), 2.4 * u, 2.4 * u)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawRoundedRect(QRectF(cx - 3.6 * u, cy - 5.0 * u, 7.2 * u, 3.0 * u), 1.0 * u, 1.0 * u)
        for ry in (0.4, 3.4):
            for rx in (-2.5, 0.0, 2.5):
                p.drawEllipse(QPointF(cx + rx * u, cy + ry * u), 0.9 * u, 0.9 * u)

    elif kind == "timer":
        p.drawEllipse(QPointF(cx, cy + 1.0 * u), 6.2 * u, 6.2 * u)
        p.drawLine(QPointF(cx - 2.2 * u, cy - 7.2 * u), QPointF(cx + 2.2 * u, cy - 7.2 * u))
        p.drawLine(QPointF(cx, cy - 7.2 * u), QPointF(cx, cy - 5.2 * u))
        p.drawLine(QPointF(cx, cy + 1.0 * u), QPointF(cx + 2.8 * u, cy - 1.6 * u))

    elif kind == "capture":
        # Viewfinder corners + center dot
        o = 6.6 * u
        ln = 3.2 * u
        for sx_d in (-1, 1):
            for sy_d in (-1, 1):
                px = cx + sx_d * o
                py = cy + sy_d * o
                p.drawLine(QPointF(px, py), QPointF(px - sx_d * ln, py))
                p.drawLine(QPointF(px, py), QPointF(px, py - sy_d * ln))
        p.drawEllipse(QPointF(cx, cy), 2.9 * u, 2.9 * u)

    elif kind == "camera":
        p.drawRoundedRect(QRectF(cx - 7.6 * u, cy - 4.4 * u, 15.2 * u, 10.6 * u), 2.4 * u, 2.4 * u)
        p.drawLine(QPointF(cx - 3.0 * u, cy - 4.4 * u), QPointF(cx - 1.8 * u, cy - 6.8 * u))
        p.drawLine(QPointF(cx - 1.8 * u, cy - 6.8 * u), QPointF(cx + 1.8 * u, cy - 6.8 * u))
        p.drawLine(QPointF(cx + 1.8 * u, cy - 6.8 * u), QPointF(cx + 3.0 * u, cy - 4.4 * u))
        p.drawEllipse(QPointF(cx, cy + 1.0 * u), 3.0 * u, 3.0 * u)

    elif kind == "waveform":
        heights = [2.6, 5.4, 7.6, 4.4, 2.4]
        for i, h_u in enumerate(heights):
            x = cx + (i - 2) * 3.2 * u
            p.drawLine(QPointF(x, cy - h_u * u), QPointF(x, cy + h_u * u))

    elif kind == "ai_knot":
        # Crisp 6-petal rosette inspired by Image 2's AI Quick Actions mark
        pen.setWidthF(max(1.3, 1.85 * u))
        p.setPen(pen)
        for i in range(6):
            p.save()
            p.translate(cx, cy)
            p.rotate(i * 60.0)
            path = QPainterPath()
            path.moveTo(0, -1.8 * u)
            path.cubicTo(4.2 * u, -2.0 * u, 5.6 * u, -6.2 * u, 0.8 * u, -7.2 * u)
            path.cubicTo(-2.6 * u, -7.6 * u, -4.4 * u, -4.2 * u, -2.2 * u, -1.2 * u)
            p.drawPath(path)
            p.restore()

    elif kind == "search":
        p.drawEllipse(QPointF(cx - 1.5 * u, cy - 1.5 * u), 5.6 * u, 5.6 * u)
        p.drawLine(QPointF(cx + 2.6 * u, cy + 2.6 * u), QPointF(cx + 7.2 * u, cy + 7.2 * u))

    elif kind == "apps":
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        for r_i in (-4.4, 0.0, 4.4):
            for c_i in (-4.4, 0.0, 4.4):
                p.drawEllipse(QPointF(cx + c_i * u, cy + r_i * u), 1.45 * u, 1.45 * u)

    elif kind == "folder":
        f = QPainterPath()
        f.moveTo(cx - 7.4 * u, cy - 3.6 * u)
        f.lineTo(cx - 7.4 * u, cy - 5.2 * u)
        f.quadTo(cx - 7.4 * u, cy - 6.6 * u, cx - 5.8 * u, cy - 6.6 * u)
        f.lineTo(cx - 1.8 * u, cy - 6.6 * u)
        f.lineTo(cx - 0.2 * u, cy - 4.4 * u)
        f.lineTo(cx + 5.8 * u, cy - 4.4 * u)
        f.quadTo(cx + 7.4 * u, cy - 4.4 * u, cx + 7.4 * u, cy - 2.8 * u)
        f.lineTo(cx + 7.4 * u, cy + 5.0 * u)
        f.quadTo(cx + 7.4 * u, cy + 6.6 * u, cx + 5.8 * u, cy + 6.6 * u)
        f.lineTo(cx - 5.8 * u, cy + 6.6 * u)
        f.quadTo(cx - 7.4 * u, cy + 6.6 * u, cx - 7.4 * u, cy + 5.0 * u)
        f.closeSubpath()
        p.drawPath(f)

    elif kind == "actions":
        p.drawPolygon(QPolygonF([
            QPointF(cx, cy - 6.6 * u),
            QPointF(cx + 7.0 * u, cy - 2.6 * u),
            QPointF(cx, cy + 1.2 * u),
            QPointF(cx - 7.0 * u, cy - 2.6 * u),
        ]))
        p.drawLine(QPointF(cx - 7.0 * u, cy + 1.6 * u), QPointF(cx, cy + 5.4 * u))
        p.drawLine(QPointF(cx + 7.0 * u, cy + 1.6 * u), QPointF(cx, cy + 5.4 * u))

    elif kind == "clipboard":
        p.drawRoundedRect(QRectF(cx - 5.4 * u, cy - 5.2 * u, 10.8 * u, 12.6 * u), 2.0 * u, 2.0 * u)
        p.drawRoundedRect(QRectF(cx - 2.6 * u, cy - 7.0 * u, 5.2 * u, 3.0 * u), 1.0 * u, 1.0 * u)
        p.drawLine(QPointF(cx - 2.8 * u, cy - 0.5 * u), QPointF(cx + 2.8 * u, cy - 0.5 * u))
        p.drawLine(QPointF(cx - 2.8 * u, cy + 3.0 * u), QPointF(cx + 2.0 * u, cy + 3.0 * u))

    elif kind == "minus":
        p.drawLine(QPointF(cx - 4.4 * u, cy), QPointF(cx + 4.4 * u, cy))

    elif kind == "plus":
        p.drawLine(QPointF(cx - 4.4 * u, cy), QPointF(cx + 4.4 * u, cy))
        p.drawLine(QPointF(cx, cy - 4.4 * u), QPointF(cx, cy + 4.4 * u))

    elif kind == "note":
        p.drawRoundedRect(QRectF(cx - 6.0 * u, cy - 6.4 * u, 12.0 * u, 12.8 * u), 2.2 * u, 2.2 * u)
        p.drawLine(QPointF(cx - 3.0 * u, cy - 2.2 * u), QPointF(cx + 3.0 * u, cy - 2.2 * u))
        p.drawLine(QPointF(cx - 3.0 * u, cy + 1.2 * u), QPointF(cx + 1.6 * u, cy + 1.2 * u))

    elif kind == "bulb":
        p.drawEllipse(QPointF(cx, cy - 1.8 * u), 4.8 * u, 4.8 * u)
        p.drawLine(QPointF(cx - 2.2 * u, cy + 4.6 * u), QPointF(cx + 2.2 * u, cy + 4.6 * u))
        p.drawLine(QPointF(cx - 1.6 * u, cy + 6.8 * u), QPointF(cx + 1.6 * u, cy + 6.8 * u))

    elif kind == "video":
        p.drawRoundedRect(QRectF(cx - 7.4 * u, cy - 4.6 * u, 10.6 * u, 9.2 * u), 2.2 * u, 2.2 * u)
        p.drawPolygon(QPolygonF([
            QPointF(cx + 3.4 * u, cy - 1.6 * u),
            QPointF(cx + 7.6 * u, cy - 4.0 * u),
            QPointF(cx + 7.6 * u, cy + 4.0 * u),
            QPointF(cx + 3.4 * u, cy + 1.6 * u),
        ]))

    elif kind == "mic":
        p.drawRoundedRect(QRectF(cx - 2.8 * u, cy - 6.6 * u, 5.6 * u, 8.6 * u), 2.8 * u, 2.8 * u)
        p.drawArc(QRectF(cx - 5.2 * u, cy - 2.2 * u, 10.4 * u, 7.6 * u), 180 * 16, 180 * 16)
        p.drawLine(QPointF(cx, cy + 5.4 * u), QPointF(cx, cy + 7.8 * u))

    elif kind == "screen":
        p.drawRoundedRect(QRectF(cx - 7.2 * u, cy - 5.4 * u, 14.4 * u, 9.8 * u), 2.0 * u, 2.0 * u)
        p.drawLine(QPointF(cx - 3.0 * u, cy + 6.6 * u), QPointF(cx + 3.0 * u, cy + 6.6 * u))

    elif kind == "music_shazam":
        p.drawArc(QRectF(cx - 4.8 * u, cy - 5.6 * u, 7.4 * u, 7.4 * u), 45 * 16, 190 * 16)
        p.drawArc(QRectF(cx - 2.6 * u, cy - 1.8 * u, 7.4 * u, 7.4 * u), -135 * 16, 190 * 16)

    elif kind == "alarm":
        p.drawEllipse(QPointF(cx, cy + 0.8 * u), 5.6 * u, 5.6 * u)
        p.drawLine(QPointF(cx, cy - 2.2 * u), QPointF(cx, cy + 1.0 * u))
        p.drawLine(QPointF(cx, cy + 1.0 * u), QPointF(cx + 2.4 * u, cy + 2.4 * u))
        p.drawLine(QPointF(cx - 5.8 * u, cy - 5.0 * u), QPointF(cx - 3.4 * u, cy - 6.8 * u))
        p.drawLine(QPointF(cx + 5.8 * u, cy - 5.0 * u), QPointF(cx + 3.4 * u, cy - 6.8 * u))

    elif kind == "send":
        p.drawPolygon(QPolygonF([
            QPointF(cx - 6.4 * u, cy - 0.6 * u),
            QPointF(cx + 6.8 * u, cy - 6.2 * u),
            QPointF(cx + 1.0 * u, cy + 6.8 * u),
            QPointF(cx - 0.8 * u, cy + 1.2 * u),
        ]))

    elif kind == "photo":
        p.drawRoundedRect(QRectF(cx - 6.6 * u, cy - 5.2 * u, 13.2 * u, 10.4 * u), 2.0 * u, 2.0 * u)
        p.drawEllipse(QPointF(cx - 2.8 * u, cy - 1.8 * u), 1.4 * u, 1.4 * u)
        p.drawLine(QPointF(cx - 5.4 * u, cy + 4.0 * u), QPointF(cx - 1.0 * u, cy - 0.2 * u))
        p.drawLine(QPointF(cx - 1.0 * u, cy - 0.2 * u), QPointF(cx + 1.8 * u, cy + 2.4 * u))
        p.drawLine(QPointF(cx + 1.8 * u, cy + 2.4 * u), QPointF(cx + 4.0 * u, cy + 0.6 * u))
        p.drawLine(QPointF(cx + 4.0 * u, cy + 0.6 * u), QPointF(cx + 5.6 * u, cy + 4.0 * u))

    elif kind == "rocket":
        p.drawPolygon(QPolygonF([
            QPointF(cx, cy - 7.4 * u),
            QPointF(cx + 3.8 * u, cy - 1.6 * u),
            QPointF(cx + 3.2 * u, cy + 4.0 * u),
            QPointF(cx - 3.2 * u, cy + 4.0 * u),
            QPointF(cx - 3.8 * u, cy - 1.6 * u),
        ]))
        p.drawEllipse(QPointF(cx, cy - 1.6 * u), 1.4 * u, 1.4 * u)
        p.drawLine(QPointF(cx - 3.2 * u, cy + 2.0 * u), QPointF(cx - 6.0 * u, cy + 5.2 * u))
        p.drawLine(QPointF(cx + 3.2 * u, cy + 2.0 * u), QPointF(cx + 6.0 * u, cy + 5.2 * u))

    elif kind == "controller":
        p.drawRoundedRect(QRectF(cx - 7.8 * u, cy - 4.0 * u, 15.6 * u, 8.6 * u), 4.2 * u, 4.2 * u)
        p.drawLine(QPointF(cx - 4.6 * u, cy), QPointF(cx - 2.0 * u, cy))
        p.drawLine(QPointF(cx - 3.3 * u, cy - 1.3 * u), QPointF(cx - 3.3 * u, cy + 1.3 * u))
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(color)
        p.drawEllipse(QPointF(cx + 2.8 * u, cy - 0.8 * u), 0.9 * u, 0.9 * u)
        p.drawEllipse(QPointF(cx + 4.6 * u, cy + 0.8 * u), 0.9 * u, 0.9 * u)

    elif kind == "butterfly":
        # Vibrant gradient Journal butterfly emblem matching Image 1
        p.setPen(Qt.PenStyle.NoPen)
        lw = QPainterPath()
        lw.moveTo(cx, cy)
        lw.cubicTo(cx - 7.2 * u, cy - 8.2 * u, cx - 9.2 * u, cy + 1.0 * u, cx - 2.2 * u, cy + 1.4 * u)
        lw.cubicTo(cx - 7.6 * u, cy + 3.2 * u, cx - 4.8 * u, cy + 8.6 * u, cx, cy + 3.2 * u)
        lw.closeSubpath()
        lg = QLinearGradient(cx - 8 * u, cy - 6 * u, cx, cy + 6 * u)
        lg.setColorAt(0.0, QColor("#A855F7"))
        lg.setColorAt(0.55, QColor("#6366F1"))
        lg.setColorAt(1.0, QColor("#3B82F6"))
        p.fillPath(lw, lg)

        rw = QPainterPath()
        rw.moveTo(cx, cy)
        rw.cubicTo(cx + 7.2 * u, cy - 8.2 * u, cx + 9.2 * u, cy + 1.0 * u, cx + 2.2 * u, cy + 1.4 * u)
        rw.cubicTo(cx + 7.6 * u, cy + 3.2 * u, cx + 4.8 * u, cy + 8.6 * u, cx, cy + 3.2 * u)
        rw.closeSubpath()
        rg = QLinearGradient(cx + 8 * u, cy - 6 * u, cx, cy + 6 * u)
        rg.setColorAt(0.0, QColor("#F472B6"))
        rg.setColorAt(0.55, QColor("#FB7185"))
        rg.setColorAt(1.0, QColor("#FB923C"))
        p.fillPath(rw, rg)

    elif kind == "sparkle_orb":
        # Private Cloud Compute / Intelligence glowing ring matching Image 1
        g = QLinearGradient(rect.topLeft(), rect.bottomRight())
        g.setColorAt(0.0, QColor("#38BDF8"))
        g.setColorAt(0.35, QColor("#A855F7"))
        g.setColorAt(0.7, QColor("#EC4899"))
        g.setColorAt(1.0, QColor("#FB923C"))
        p.setPen(QPen(QBrush(g), max(1.6, 2.4 * u)))
        p.drawEllipse(QPointF(cx, cy), 6.2 * u, 6.2 * u)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(g)
        star = QPainterPath()
        star.moveTo(cx, cy - 3.6 * u)
        star.quadTo(cx + 0.6 * u, cy - 0.6 * u, cx + 3.6 * u, cy)
        star.quadTo(cx + 0.6 * u, cy + 0.6 * u, cx, cy + 3.6 * u)
        star.quadTo(cx - 0.6 * u, cy + 0.6 * u, cx - 3.6 * u, cy)
        star.quadTo(cx - 0.6 * u, cy - 0.6 * u, cx, cy - 3.6 * u)
        p.drawPath(star)

    elif kind == "tahoe_logo":
        # Sleek liquid glass wave-mountain badge for TahoeOS 26
        p.setPen(Qt.PenStyle.NoPen)
        bg = QLinearGradient(rect.topLeft(), rect.bottomRight())
        bg.setColorAt(0.0, QColor("#93C5FD"))
        bg.setColorAt(0.5, QColor("#2563EB"))
        bg.setColorAt(1.0, QColor("#06B6D4"))
        p.setBrush(bg)
        p.drawRoundedRect(rect.adjusted(1.5 * u, 1.5 * u, -1.5 * u, -1.5 * u), 5.6 * u, 5.6 * u)
        wave = QPainterPath()
        wave.moveTo(rect.left() + 1.5 * u, cy + 3.5 * u)
        wave.cubicTo(cx - 3 * u, cy - 3.5 * u, cx + 2 * u, cy + 5.0 * u, rect.right() - 1.5 * u, cy - 2.0 * u)
        wave.lineTo(rect.right() - 1.5 * u, rect.bottom() - 1.5 * u)
        wave.lineTo(rect.left() + 1.5 * u, rect.bottom() - 1.5 * u)
        wave.closeSubpath()
        p.setBrush(QColor(255, 255, 255, 92))
        p.drawPath(wave)
        p.setPen(QPen(QColor(255, 255, 255, 190), 1.0))
        p.setBrush(Qt.BrushStyle.NoBrush)
        p.drawRoundedRect(rect.adjusted(1.5 * u, 1.5 * u, -1.5 * u, -1.5 * u), 5.6 * u, 5.6 * u)

    p.restore()


def paint_mountain_fallback(w: int, h: int, radius: float = 22.0) -> QPixmap:
    """Crisp alpine ridge photo-style fallback if tahoe-photo-mountain.png is absent."""
    pm = QPixmap(w, h)
    pm.fill(Qt.GlobalColor.transparent)
    p = QPainter(pm)
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
    clip = QPainterPath()
    clip.addRoundedRect(QRectF(0, 0, w, h), radius, radius)
    p.setClipPath(clip)

    # Sky
    sky = QLinearGradient(0, 0, 0, h * 0.58)
    sky.setColorAt(0.0, QColor("#6EA4D6"))
    sky.setColorAt(0.55, QColor("#A9C8E4"))
    sky.setColorAt(1.0, QColor("#D5E4F0"))
    p.fillRect(0, 0, w, h, sky)

    # Soft clouds
    p.setPen(Qt.PenStyle.NoPen)
    for cx, cy, rw, rh, alpha in [
        (0.28, 0.24, 0.42, 0.16, 175),
        (0.66, 0.18, 0.52, 0.18, 195),
        (0.48, 0.30, 0.58, 0.14, 150),
    ]:
        g = QRadialGradient(QPointF(w * cx, h * cy), w * rw * 0.5)
        g.setColorAt(0.0, QColor(255, 255, 255, alpha))
        g.setColorAt(1.0, QColor(255, 255, 255, 0))
        p.setBrush(g)
        p.drawEllipse(QRectF(w * (cx - rw / 2), h * (cy - rh / 2), w * rw, h * rh))

    # Distant ridge
    far = QPainterPath()
    far.moveTo(0, h * 0.62)
    far.lineTo(w * 0.18, h * 0.48)
    far.lineTo(w * 0.44, h * 0.54)
    far.lineTo(w * 0.72, h * 0.44)
    far.lineTo(w, h * 0.52)
    far.lineTo(w, h)
    far.lineTo(0, h)
    far.closeSubpath()
    fg = QLinearGradient(0, h * 0.42, 0, h * 0.72)
    fg.setColorAt(0.0, QColor("#4D6A88"))
    fg.setColorAt(1.0, QColor("#2D4A5E"))
    p.fillPath(far, fg)

    # Main green-slate alpine peak
    mid = QPainterPath()
    mid.moveTo(0, h * 0.66)
    mid.quadraticCurveTo(w * 0.28, h * 0.46, w * 0.54, h * 0.40)
    mid.quadraticCurveTo(w * 0.78, h * 0.45, w, h * 0.64)
    mid.lineTo(w, h)
    mid.lineTo(0, h)
    mid.closeSubpath()
    mg = QLinearGradient(0, h * 0.38, w * 0.3, h)
    mg.setColorAt(0.0, QColor("#36504B"))
    mg.setColorAt(0.45, QColor("#2B473E"))
    mg.setColorAt(1.0, QColor("#182B24"))
    p.fillPath(mid, mg)

    # Foreground shadowed ridge
    front = QPainterPath()
    front.moveTo(0, h * 0.78)
    front.quadraticCurveTo(w * 0.36, h * 0.62, w * 0.72, h * 0.80)
    front.lineTo(w, h * 0.74)
    front.lineTo(w, h)
    front.lineTo(0, h)
    front.closeSubpath()
    p.fillPath(front, QColor("#1E3328"))

    p.end()
    return pm


def paint_mac_folder(
    size: int,
    top_hex: str = "#5EC2FF",
    bottom_hex: str = "#1C86EE",
    symbol: str = "",
    rainbow: bool = False,
) -> QPixmap:
    """Paint a glossy macOS Tahoe 26 folder icon matching Image 1's folder customization row."""
    pm = QPixmap(size, size)
    pm.fill(Qt.GlobalColor.transparent)
    p = QPainter(pm)
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
    s = float(size)
    u = s / 64.0

    # Back tab
    tab = QPainterPath()
    tab.moveTo(5 * u, 16 * u)
    tab.quadTo(5 * u, 11 * u, 10 * u, 11 * u)
    tab.lineTo(24 * u, 11 * u)
    tab.quadTo(27 * u, 11 * u, 29 * u, 14 * u)
    tab.lineTo(32 * u, 18 * u)
    tab.lineTo(54 * u, 18 * u)
    tab.quadTo(59 * u, 18 * u, 59 * u, 23 * u)
    tab.lineTo(59 * u, 48 * u)
    tab.quadTo(59 * u, 53 * u, 54 * u, 53 * u)
    tab.lineTo(10 * u, 53 * u)
    tab.quadTo(5 * u, 53 * u, 5 * u, 48 * u)
    tab.closeSubpath()

    if rainbow:
        tg = QLinearGradient(5 * u, 12 * u, 59 * u, 12 * u)
        tg.setColorAt(0.0, QColor("#0284C7"))
        tg.setColorAt(0.25, QColor("#16A34A"))
        tg.setColorAt(0.5, QColor("#EAB308"))
        tg.setColorAt(0.75, QColor("#F97316"))
        tg.setColorAt(1.0, QColor("#DC2626"))
        p.fillPath(tab, tg)
    else:
        p.fillPath(tab, QColor(bottom_hex).darker(118))

    # Front rounded body
    body = QPainterPath()
    body.addRoundedRect(QRectF(5 * u, 21 * u, 54 * u, 33 * u), 6.5 * u, 6.5 * u)
    if rainbow:
        bg = QLinearGradient(5 * u, 21 * u, 59 * u, 54 * u)
        bg.setColorAt(0.0, QColor("#38BDF8"))
        bg.setColorAt(0.28, QColor("#4ADE80"))
        bg.setColorAt(0.52, QColor("#FACC15"))
        bg.setColorAt(0.76, QColor("#FB923C"))
        bg.setColorAt(1.0, QColor("#F43F5E"))
        p.fillPath(body, bg)
    else:
        bg = QLinearGradient(0, 21 * u, 0, 54 * u)
        bg.setColorAt(0.0, QColor(top_hex))
        bg.setColorAt(1.0, QColor(bottom_hex))
        p.fillPath(body, bg)

    # Subtle top glass rim
    p.setPen(QPen(QColor(255, 255, 255, 165), max(1.0, 1.3 * u)))
    p.drawLine(QPointF(11 * u, 22.2 * u), QPointF(53 * u, 22.2 * u))

    if symbol:
        f = QFont("Noto Color Emoji", int(18 * u))
        p.setFont(f)
        p.setPen(QColor(255, 255, 255, 228))
        p.drawText(QRectF(5 * u, 23 * u, 54 * u, 30 * u), Qt.AlignmentFlag.AlignCenter, symbol)

    p.end()
    return pm


def make_tahoe_size(w: int, h: int) -> QSize:
    return QSize(max(1, int(w)), max(1, int(h)))
