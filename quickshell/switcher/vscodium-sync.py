#!/usr/bin/env python3
"""Sync the active Quickshell theme into VSCodium.

Reads a theme's Theme.qml (+ optional theme.conf for the terminal/syntax hues) and writes
workbench colours, syntax colours and terminal colours into VSCodium's settings.json.
VSCodium applies settings.json changes live, so no reload is needed.

Usage:
    vscodium-sync.py [Theme.qml] [theme.conf] [--settings PATH ...] [--dry-run]

Defaults: ~/.config/quickshell/Theme.qml and ~/.config/kitty/theme.conf.
Only a marked block in settings.json is managed; everything else is left alone.
"""
import argparse, json, os, re, shutil, sys
from pathlib import Path

DARK_BASE = "Default Dark Modern"    # base theme for anything not overridden below
LIGHT_BASE = "Default Light Modern"
BEGIN = "// >>> quickshell-theme (managed by vscodium-sync.py - do not edit between these markers)"
END = "// <<< quickshell-theme"
MANAGED_KEYS = ["workbench.colorTheme", "workbench.colorCustomizations",
                "editor.tokenColorCustomizations", "editor.semanticTokenColorCustomizations"]
REQUIRED = ["surface", "overlay", "muted", "text", "accent", "accentText", "inactive",
            "hover", "red", "clock", "wifi", "bt", "audio"]

# ───────────────────────── colour helpers ─────────────────────────
def rgb(h): h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def hx(c): return "#%02x%02x%02x" % tuple(max(0, min(255, round(v))) for v in c)
def mix(a, b, t): return hx(tuple(x + (y - x) * t for x, y in zip(rgb(a), rgb(b))))
def alpha(h, a): return h[:7] + "%02x" % round(a * 255)

def lum(h):
    c = [v / 255 for v in rgb(h)]
    c = [v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4 for v in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]

def contrast(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)

def ensure(fg, bg, minimum, toward):
    """Nudge fg toward `toward` until it reaches the contrast ratio against bg."""
    for _ in range(25):
        if contrast(fg, bg) >= minimum:
            break
        fg = mix(fg, toward, 0.1)
    return fg

# ───────────────────────── reading the theme ─────────────────────────
COLOR_RX = re.compile(r'property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"')
BAR_HEX_RX = re.compile(r'property color bar:\s*Qt\.rgba\(\s*0x([0-9a-fA-F]{2})/255,\s*0x([0-9a-fA-F]{2})/255,\s*0x([0-9a-fA-F]{2})/255')
BAR_DEC_RX = re.compile(r'property color bar:\s*Qt\.rgba\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)')

def read_theme(qml_path):
    text = Path(qml_path).read_text(encoding="utf-8")
    tok = {k: v[:7].lower() for k, v in COLOR_RX.findall(text)}
    missing = [k for k in REQUIRED if k not in tok]
    if missing:
        raise ValueError(f"{qml_path}: missing colour tokens {missing}")
    m = BAR_HEX_RX.search(text)
    if m:
        bar = "#" + "".join(m.groups()).lower()
    else:
        m = BAR_DEC_RX.search(text)
        bar = hx(tuple(float(x) * 255 for x in m.groups())) if m else mix(tok["surface"], tok["text"], 0.05)
    return tok, bar

def read_kitty(conf_path):
    out = {"ansi": None}
    p = Path(conf_path)
    if not p.is_file():
        return out
    vals = dict(re.findall(r"^(\w+)\s+(#[0-9a-fA-F]{6})\s*$", p.read_text(encoding="utf-8"), re.M))
    vals = {k: v.lower() for k, v in vals.items()}
    ansi = [vals.get(f"color{i}") for i in range(16)]
    if all(ansi):
        out["ansi"] = ansi
    for k in ("foreground", "background", "selection_background", "cursor"):
        if k in vals:
            out[k] = vals[k]
    return out

# ───────────────────────── theme -> VSCodium ─────────────────────────
def build(tok, bar, kit):
    T = tok
    text, surface, overlay, muted = T["text"], T["surface"], T["overlay"], T["muted"]
    accent, accent_text, inactive = T["accent"], T["accentText"], T["inactive"]
    orange, red_tok = T["hover"], T["red"]
    dark = lum(surface) < 0.4
    ansi = kit.get("ansi") or [surface, red_tok, T["audio"], T["clock"], T["wifi"], T["bt"], T["wifi"], text,
                               muted, red_tok, T["audio"], T["clock"], T["wifi"], T["bt"], T["wifi"], text]
    ed_bg = surface
    S = lambda c, m=3.8: ensure(c, ed_bg, m, text)   # keep syntax colours readable on the editor background
    red, green, yellow, blue, magenta, cyan = (S(ansi[i]) for i in (9, 10, 11, 12, 13, 14))
    orange = S(orange)
    comment = ensure(muted, ed_bg, 3.0, text)
    gutter = ensure(muted, ed_bg, 2.5, text)
    tab_idle = ensure(inactive, bar, 4.0, text)
    term_bg = kit.get("background", surface)
    term_fg = kit.get("foreground", text)

    wb = {
        # base
        "foreground": text, "focusBorder": accent, "descriptionForeground": inactive,
        "disabledForeground": gutter, "errorForeground": red, "icon.foreground": inactive,
        "widget.shadow": "#00000066", "selection.background": alpha(accent, 0.4),
        "textLink.foreground": accent, "textLink.activeForeground": orange,
        "textPreformat.foreground": green, "textCodeBlock.background": bar,
        "textBlockQuote.background": bar, "textBlockQuote.border": overlay, "textSeparator.foreground": overlay,
        # buttons / badges / progress
        "button.background": accent, "button.foreground": accent_text,
        "button.hoverBackground": mix(accent, text, 0.15),
        "button.secondaryBackground": overlay, "button.secondaryForeground": text,
        "button.secondaryHoverBackground": mix(overlay, text, 0.1),
        "badge.background": accent, "badge.foreground": accent_text, "progressBar.background": accent,
        # inputs / dropdowns / menus
        "input.background": bar, "input.foreground": text, "input.border": overlay,
        "input.placeholderForeground": gutter, "inputOption.activeBorder": accent,
        "inputOption.activeBackground": alpha(accent, 0.25), "inputValidation.errorBorder": red,
        "inputValidation.errorBackground": bar, "inputValidation.warningBorder": orange,
        "inputValidation.infoBorder": blue,
        "dropdown.background": bar, "dropdown.foreground": text, "dropdown.border": overlay,
        "menu.background": bar, "menu.foreground": text, "menu.selectionBackground": overlay,
        "menu.selectionForeground": text, "menu.separatorBackground": overlay,
        "quickInput.background": bar, "quickInput.foreground": text,
        "quickInputList.focusBackground": overlay, "pickerGroup.foreground": accent, "pickerGroup.border": overlay,
        # lists / trees
        "list.activeSelectionBackground": overlay, "list.activeSelectionForeground": text,
        "list.inactiveSelectionBackground": alpha(overlay, 0.6), "list.inactiveSelectionForeground": text,
        "list.hoverBackground": alpha(overlay, 0.5), "list.focusBackground": overlay,
        "list.highlightForeground": accent, "list.errorForeground": red, "list.warningForeground": orange,
        "tree.indentGuidesStroke": overlay,
        # scrollbars
        "scrollbarSlider.background": alpha(overlay, 0.6), "scrollbarSlider.hoverBackground": alpha(overlay, 0.9),
        "scrollbarSlider.activeBackground": gutter,
        # window chrome
        "titleBar.activeBackground": bar, "titleBar.activeForeground": text,
        "titleBar.inactiveBackground": bar, "titleBar.inactiveForeground": gutter, "titleBar.border": overlay,
        "activityBar.background": bar, "activityBar.foreground": accent, "activityBar.inactiveForeground": gutter,
        "activityBar.border": overlay, "activityBar.activeBorder": accent,
        "activityBarBadge.background": accent, "activityBarBadge.foreground": accent_text,
        "sideBar.background": surface, "sideBar.foreground": text, "sideBar.border": overlay,
        "sideBarTitle.foreground": text, "sideBarSectionHeader.background": bar,
        "sideBarSectionHeader.foreground": inactive, "sideBarSectionHeader.border": overlay,
        "statusBar.background": bar, "statusBar.foreground": text, "statusBar.border": overlay,
        "statusBar.noFolderBackground": bar, "statusBar.debuggingBackground": orange,
        "statusBar.debuggingForeground": surface, "statusBarItem.hoverBackground": overlay,
        "statusBarItem.remoteBackground": accent, "statusBarItem.remoteForeground": accent_text,
        "statusBarItem.prominentBackground": overlay,
        "notifications.background": bar, "notifications.foreground": text, "notifications.border": overlay,
        "notificationCenterHeader.background": overlay,
        "breadcrumb.foreground": inactive, "breadcrumb.focusForeground": text,
        "breadcrumb.activeSelectionForeground": text, "breadcrumbPicker.background": bar,
        # tabs / groups
        "editorGroup.border": overlay, "editorGroupHeader.tabsBackground": bar,
        "editorGroupHeader.tabsBorder": overlay, "editorGroupHeader.noTabsBackground": surface,
        "tab.activeBackground": surface, "tab.activeForeground": text, "tab.inactiveBackground": bar,
        "tab.inactiveForeground": tab_idle, "tab.border": overlay, "tab.activeBorderTop": accent,
        "tab.hoverBackground": alpha(overlay, 0.5), "tab.unfocusedActiveForeground": tab_idle,
        "tab.unfocusedActiveBackground": surface,
        # editor
        "editor.background": ed_bg, "editor.foreground": text,
        "editorLineNumber.foreground": gutter, "editorLineNumber.activeForeground": text,
        "editor.selectionBackground": overlay, "editor.inactiveSelectionBackground": alpha(overlay, 0.6),
        "editor.selectionHighlightBackground": alpha(overlay, 0.6),
        "editor.wordHighlightBackground": alpha(overlay, 0.6), "editor.wordHighlightStrongBackground": alpha(overlay, 0.9),
        "editor.findMatchBackground": alpha(accent, 0.35), "editor.findMatchHighlightBackground": alpha(accent, 0.2),
        "editor.lineHighlightBackground": alpha(overlay, 0.35), "editor.lineHighlightBorder": "#00000000",
        "editorCursor.foreground": accent, "editorWhitespace.foreground": overlay,
        "editorIndentGuide.background1": overlay, "editorIndentGuide.activeBackground1": gutter,
        "editorBracketMatch.background": alpha(accent, 0.2), "editorBracketMatch.border": accent,
        "editorRuler.foreground": overlay, "editorLink.activeForeground": accent,
        "editorError.foreground": red, "editorWarning.foreground": orange, "editorInfo.foreground": blue,
        "editorHint.foreground": green, "editorGutter.background": ed_bg,
        "editorGutter.modifiedBackground": blue, "editorGutter.addedBackground": green,
        "editorGutter.deletedBackground": red, "editorOverviewRuler.border": overlay,
        "minimap.background": ed_bg, "minimapSlider.background": alpha(overlay, 0.35),
        "editorWidget.background": bar, "editorWidget.border": overlay, "editorWidget.foreground": text,
        "editorSuggestWidget.background": bar, "editorSuggestWidget.border": overlay,
        "editorSuggestWidget.foreground": text, "editorSuggestWidget.selectedBackground": overlay,
        "editorSuggestWidget.highlightForeground": accent,
        "editorHoverWidget.background": bar, "editorHoverWidget.border": overlay,
        "peekView.border": accent, "peekViewEditor.background": bar, "peekViewResult.background": bar,
        "peekViewTitle.background": bar, "peekViewResult.selectionBackground": overlay,
        "diffEditor.insertedTextBackground": alpha(green, 0.15), "diffEditor.removedTextBackground": alpha(red, 0.15),
        # panel / terminal
        "panel.background": surface, "panel.border": overlay, "panelTitle.activeForeground": text,
        "panelTitle.inactiveForeground": inactive, "panelTitle.activeBorder": accent,
        "terminal.background": term_bg, "terminal.foreground": term_fg,
        "terminal.selectionBackground": kit.get("selection_background", overlay),
        "terminalCursor.foreground": kit.get("cursor", term_fg), "terminalCursor.background": term_bg,
        # git
        "gitDecoration.modifiedResourceForeground": yellow, "gitDecoration.addedResourceForeground": green,
        "gitDecoration.untrackedResourceForeground": green, "gitDecoration.deletedResourceForeground": red,
        "gitDecoration.conflictingResourceForeground": orange, "gitDecoration.ignoredResourceForeground": gutter,
        "gitDecoration.submoduleResourceForeground": cyan,
    }
    names = ["Black", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"]
    for i, n in enumerate(names):
        wb[f"terminal.ansi{n}"] = ansi[i]
        wb[f"terminal.ansiBright{n}"] = ansi[i + 8]

    def rule(scopes, fg, style=None):
        s = {"foreground": fg}
        if style:
            s["fontStyle"] = style
        return {"scope": scopes, "settings": s}

    rules = [
        rule(["comment", "punctuation.definition.comment"], comment, "italic"),
        rule(["keyword", "storage", "storage.type", "storage.modifier"], magenta),
        rule(["keyword.operator"], cyan),
        rule(["string", "string.quoted"], green),
        rule(["constant.character.escape", "string.regexp"], cyan),
        rule(["constant.numeric", "constant.language", "constant.other"], orange),
        rule(["entity.name.function", "support.function", "meta.function-call"], blue),
        rule(["entity.name.type", "entity.name.class", "support.type", "support.class",
              "entity.other.inherited-class", "entity.name.namespace", "entity.name.module"], yellow),
        rule(["variable", "variable.other"], text),
        rule(["variable.parameter"], orange),
        rule(["variable.other.property", "variable.other.object.property", "support.type.property-name",
              "meta.object-literal.key"], cyan),
        rule(["entity.name.tag"], red),
        rule(["entity.other.attribute-name"], yellow),
        rule(["meta.decorator", "entity.name.function.decorator", "storage.type.annotation"], orange),
        rule(["punctuation", "meta.brace"], inactive),
        rule(["markup.heading", "entity.name.section"], S(accent), "bold"),
        rule(["markup.bold"], text, "bold"),
        rule(["markup.italic"], text, "italic"),
        rule(["markup.inline.raw", "markup.fenced_code"], green),
        rule(["markup.underline.link"], blue, "underline"),
        rule(["invalid", "invalid.illegal"], red),
    ]
    semantic = {"enabled": True, "rules": {
        "function": blue, "method": blue, "class": yellow, "type": yellow, "interface": yellow,
        "enum": yellow, "namespace": yellow, "property": cyan, "parameter": orange, "keyword": magenta,
        "string": green, "number": orange, "comment": comment, "variable": text, "enumMember": orange,
        "macro": cyan, "decorator": orange,
    }}
    return {
        "workbench.colorTheme": DARK_BASE if dark else LIGHT_BASE,
        "workbench.colorCustomizations": wb,
        "editor.tokenColorCustomizations": {"textMateRules": rules},
        "editor.semanticTokenColorCustomizations": semantic,
    }

# ───────────────────────── settings.json (JSONC) editing ─────────────────────────
def skip_ws_comments(t, i):
    n = len(t)
    while i < n:
        if t[i] in " \t\r\n":
            i += 1
        elif t.startswith("//", i):
            j = t.find("\n", i); i = n if j < 0 else j + 1
        elif t.startswith("/*", i):
            j = t.find("*/", i + 2); i = n if j < 0 else j + 2
        else:
            break
    return i

def skip_string(t, i):
    i += 1
    while i < len(t):
        if t[i] == "\\": i += 2
        elif t[i] == '"': return i + 1
        else: i += 1
    raise ValueError("unterminated string")

def skip_value(t, i):
    i = skip_ws_comments(t, i)
    if i >= len(t):
        raise ValueError("missing value")
    c = t[i]
    if c == '"':
        return skip_string(t, i)
    if c in "{[":
        stack = ["}" if c == "{" else "]"]
        i += 1
        while stack:
            i = skip_ws_comments(t, i)
            if i >= len(t):
                raise ValueError("unterminated object/array")
            ch = t[i]
            if ch == '"': i = skip_string(t, i)
            elif ch in "{[": stack.append("}" if ch == "{" else "]"); i += 1
            elif ch in "}]":
                if ch != stack[-1]: raise ValueError("mismatched bracket")
                stack.pop(); i += 1
            else: i += 1
        return i
    while i < len(t) and t[i] not in ",}]\n\r" and not t.startswith("//", i) and not t.startswith("/*", i):
        i += 1
    return i

def loose_loads(t):
    """Parse JSON with comments and trailing commas (what VS Code accepts)."""
    out, i, n = [], 0, len(t)
    while i < n:
        c = t[i]
        if c == '"':
            j = skip_string(t, i); out.append(t[i:j]); i = j
        elif t.startswith("//", i):
            j = t.find("\n", i); i = n if j < 0 else j; out.append(" ")
        elif t.startswith("/*", i):
            j = t.find("*/", i + 2); i = n if j < 0 else j + 2; out.append(" ")
        elif c == ",":
            j = skip_ws_comments(t, i + 1)
            if j < n and t[j] in "}]": i += 1
            else: out.append(c); i += 1
        else:
            out.append(c); i += 1
    return json.loads("".join(out))

def top_level_props(t):
    i = skip_ws_comments(t, 0)
    if i >= len(t) or t[i] != "{":
        raise ValueError("settings.json is not a JSON object")
    open_i = i
    i += 1
    props = []
    while True:
        i = skip_ws_comments(t, i)
        if i >= len(t): raise ValueError("unterminated settings object")
        if t[i] == "}": return open_i, props
        if t[i] == ",": i += 1; continue
        if t[i] != '"': raise ValueError(f"unexpected character at {i}")
        ks = i; ke = skip_string(t, i); key = json.loads(t[ks:ke])
        i = skip_ws_comments(t, ke)
        if i >= len(t) or t[i] != ":": raise ValueError("expected ':'")
        i = skip_value(t, i + 1)
        ve = j = i
        while j < len(t) and t[j] in " \t": j += 1
        if j < len(t) and t[j] == ",": ve = j + 1
        props.append((key, ks, ve))

def remove_block(t):
    return re.sub(r"[ \t]*// >>> quickshell-theme.*?// <<< quickshell-theme[^\n]*\n?", "", t, flags=re.S)

def strip_keys(t, keys):
    _, props = top_level_props(t)
    for key, s, e in reversed(props):
        if key not in keys:
            continue
        ls = t.rfind("\n", 0, s) + 1
        if t[ls:s].strip() == "": s = ls
        le = e
        while le < len(t) and t[le] in " \t": le += 1
        if le >= len(t) or t[le] == "\n": e = min(len(t), le + 1)
        t = t[:s] + t[e:]
    return t

def render_block(values):
    lines = ["    " + BEGIN]
    for k, v in values.items():
        body = json.dumps(v, indent=4).replace("\n", "\n    ")
        lines.append(f"    {json.dumps(k)}: {body},")
    lines.append("    " + END)
    return "\n".join(lines) + "\n"

def without_managed(d):
    return {k: v for k, v in d.items() if k not in MANAGED_KEYS}

def sync_file(path, values):
    existed = path.exists()
    text = path.read_text(encoding="utf-8").lstrip("\ufeff") if existed else ""
    if text.strip() == "":
        text = "{\n}\n"
    before = loose_loads(text)                       # refuse to touch a file we can't parse
    new = strip_keys(remove_block(text), MANAGED_KEYS)
    open_i, _ = top_level_props(new)
    block, pos = render_block(values), open_i + 1
    j = pos
    while j < len(new) and new[j] in " \t\r": j += 1
    if j < len(new) and new[j] == "\n":             # `{` ends its line: put the block on the next line
        new = new[:j + 1] + block + new[j + 1:]
    else:                                            # `{"a": 1}` style: start a fresh line
        new = new[:pos] + "\n" + block + new[pos:]
    after = loose_loads(new)                         # prove the result is valid and nothing else changed
    if without_managed(before) != without_managed(after):
        raise ValueError("safety check failed: unrelated settings would change")
    for k, v in values.items():
        if after.get(k) != v:
            raise ValueError(f"safety check failed: {k} was not written correctly")
    if new == text:
        return "unchanged"
    backup = path.with_name(path.name + ".quickshell-backup")
    if existed and not backup.exists():
        shutil.copy2(path, backup)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(new, encoding="utf-8")
    return "updated"

def default_settings():
    home = Path.home()
    cfg = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    dirs = [cfg / "VSCodium" / "User",
            home / ".var/app/com.vscodium.codium/config/VSCodium/User"]   # Flatpak
    return [d / "settings.json" for d in dirs if d.is_dir()]

def main():
    cfg = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("theme_qml", nargs="?", default=str(cfg / "quickshell" / "Theme.qml"))
    ap.add_argument("theme_conf", nargs="?", default=str(cfg / "kitty" / "theme.conf"))
    ap.add_argument("--settings", action="append", help="settings.json to update (default: auto-detect VSCodium)")
    ap.add_argument("--dry-run", action="store_true", help="print the generated block instead of writing")
    a = ap.parse_args()
    try:
        tok, bar = read_theme(a.theme_qml)
        values = build(tok, bar, read_kitty(a.theme_conf))
        if a.dry_run:
            print(render_block(values)); return 0
        targets = [Path(p) for p in a.settings] if a.settings else default_settings()
        if not targets:
            print("VSCodium settings directory not found; nothing to do."); return 0
        for p in targets:
            print(f"{p}: {sync_file(p, values)}")
        return 0
    except Exception as e:
        print(f"vscodium-sync: {e}", file=sys.stderr); return 1

if __name__ == "__main__":
    sys.exit(main())
