"""Shared Liquid Glass design tokens and helpers for TahoeOS 26 PyQt6 apps."""
from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path
from typing import Dict

from PyQt6.QtCore import Qt
from PyQt6.QtGui import QColor, QFont
from PyQt6.QtWidgets import QGraphicsDropShadowEffect, QWidget

CONFIG_DIR = Path.home() / ".config" / "tahoe"
STATE_FILE = CONFIG_DIR / "state.json"

DEFAULT_STATE = {
    "mode": "dark",       # "dark" (v2 Liquid Glass default) or "light"
    "tint": "default",    # default/blue, purple, red, orange, yellow, green, grey
    "focus": False,
    "airdrop": True,
    "city": "San Francisco",
}


def load_state() -> Dict:
    data = dict(DEFAULT_STATE)
    try:
        if STATE_FILE.exists():
            raw = json.loads(STATE_FILE.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                data.update(raw)
    except Exception:
        pass
    return data


def save_state(updates: Dict) -> Dict:
    data = load_state()
    data.update(updates)
    try:
        CONFIG_DIR.mkdir(parents=True, exist_ok=True)
        STATE_FILE.write_text(json.dumps(data, indent=2), encoding="utf-8")
    except Exception:
        pass
    return data


def run_cmd(cmd: list[str], timeout: float = 2.5) -> str:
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


def palette(mode: str | None = None) -> Dict[str, str]:
    m = mode or load_state().get("mode", "dark")
    if m == "dark":
        return {
            "mode": "dark",
            "glass_bg": "rgba(18, 24, 38, 178)",
            "glass_card": "rgba(255, 255, 255, 22)",
            "glass_card_hover": "rgba(255, 255, 255, 38)",
            "glass_border": "rgba(255, 255, 255, 76)",
            "glass_inner": "rgba(255, 255, 255, 34)",
            "text": "#F5F7FF",
            "text_muted": "rgba(235, 240, 255, 180)",
            "accent": "#0A84FF",
            "accent_soft": "rgba(10, 132, 255, 225)",
            "input_bg": "rgba(255, 255, 255, 22)",
            "pill_off": "rgba(255, 255, 255, 28)",
            "pill_on": "#0A84FF",
            "pill_on_text": "#FFFFFF",
            "slider_track": "rgba(255, 255, 255, 42)",
            "danger": "#FF453A",
        }
    return {
        "mode": "light",
        "glass_bg": "rgba(232, 243, 255, 186)",
        "glass_card": "rgba(255, 255, 255, 118)",
        "glass_card_hover": "rgba(255, 255, 255, 165)",
        "glass_border": "rgba(255, 255, 255, 185)",
        "glass_inner": "rgba(255, 255, 255, 145)",
        "text": "#0F172A",
        "text_muted": "rgba(15, 23, 42, 168)",
        "accent": "#007AFF",
        "accent_soft": "rgba(0, 122, 255, 230)",
        "input_bg": "rgba(255, 255, 255, 155)",
        "pill_off": "rgba(255, 255, 255, 110)",
        "pill_on": "#007AFF",
        "pill_on_text": "#FFFFFF",
        "slider_track": "rgba(15, 23, 42, 34)",
        "danger": "#FF3B30",
    }


def base_qss(mode: str | None = None) -> str:
    p = palette(mode)
    return f"""
    QWidget {{
        font-family: "Inter", "Noto Sans", sans-serif;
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
        padding: 8px 14px;
        font-weight: 600;
        color: {p['text']};
    }}
    QPushButton#PillBtn:hover {{
        background-color: {p['glass_card_hover']};
    }}
    QPushButton#PillBtn[active="true"] {{
        background-color: {p['pill_on']};
        border: 1px solid rgba(255, 255, 255, 120);
        color: {p['pill_on_text']};
    }}
    QPushButton#CircleBtn {{
        background-color: {p['pill_off']};
        border: 1px solid {p['glass_inner']};
        border-radius: 20px;
        font-size: 15px;
        font-weight: 600;
        color: {p['text']};
    }}
    QPushButton#CircleBtn:hover {{
        background-color: {p['glass_card_hover']};
    }}
    QPushButton#CircleBtn[active="true"] {{
        background-color: {p['pill_on']};
        border: 1px solid rgba(255, 255, 255, 140);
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
        height: 18px;
        border-radius: 9px;
        background: {p['slider_track']};
    }}
    QSlider::sub-page:horizontal {{
        height: 18px;
        border-radius: 9px;
        background: {p['accent_soft']};
    }}
    QSlider::handle:horizontal {{
        width: 24px;
        height: 24px;
        margin: -3px 0;
        border-radius: 12px;
        background: #FFFFFF;
        border: 1px solid rgba(0, 0, 0, 32);
    }}
    QScrollBar:vertical {{
        width: 6px;
        background: transparent;
        margin: 4px 0;
    }}
    QScrollBar::handle:vertical {{
        background: rgba(120, 130, 150, 95);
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
    """


def apply_shadow(widget: QWidget, blur: int = 34, y: int = 12, alpha: int = 75) -> None:
    eff = QGraphicsDropShadowEffect(widget)
    eff.setBlurRadius(blur)
    eff.setOffset(0, y)
    eff.setColor(QColor(0, 18, 45, alpha))
    widget.setGraphicsEffect(eff)


def ui_font(size: int = 10, weight: QFont.Weight = QFont.Weight.Normal) -> QFont:
    f = QFont("Inter", size)
    f.setWeight(weight)
    return f


def set_prop(widget: QWidget, name: str, value) -> None:
    widget.setProperty(name, value)
    widget.style().unpolish(widget)
    widget.style().polish(widget)
    widget.update()
