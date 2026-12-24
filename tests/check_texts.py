#!/usr/bin/env python3
"""Every text the user sees must be in English and in Polish: Tr("English", "Polski").

Fails on a text outside Tr() in the calls that draw something, on an empty or half translated Tr(), and on
placeholders ({1}, {2}) that differ. Also checks that both sets of default profiles do the same.
Run: python tests/check_texts.py
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
STR = r'"((?:[^"`]|`.)*)"'
TR = re.compile(r"\bTr\(\s*" + STR + r"\s*,\s*" + STR + r"\s*\)")
POLISH = re.compile("[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ„]")
# calls whose literals end up on the screen
SHOWS = re.compile(r"\b(MsgBox|Toast|GText|AddText|AddButton|AddCheckbox|AddListView|FileSelect|DirSelect|Gui|errs\.Push|"
                   r"(?:A_Tray|Look|Hud|Theme|Size|Accent|Tools|Lang)Menu\.Add|WG\.Add|SetCheck)\(")
# the same in both languages: names, files, control options, languages written in their own language
SAME = {"MacroPad", "macropad", "profiles.ini: ", "MacroPad profiles", "English", "Polski", "Language · Język", "Pad", "Pad ?",
        "Text", "Picture", "Button", "×2", "‹ ", " ›",
        # not shown: keys and values from profiles.ini, results of MsgBox, events, a font and pieces of paths
        "CommandMode", "Language", "auto", "pinned", "off", "Yes", "Click", "Consolas", "' ConfigPath '", ".macropad.ini", "\\MacroPad"}
OPTION = re.compile(r"^(?:[+-]?\w*[\d%*+-]\S*|xm|ym|Checked|Default|Section|BackgroundTrans|ReadOnly|Center|NoActivate|c[A-F\d]{6}|cGray|cWhite|S16|\*|"
                    r"Background[A-F\d]{6}| )+$")


def code(line):
    """The line without its comment (a semicolon at the start or after a space, outside a string)."""
    quote, i = "", 0
    while i < len(line):
        ch = line[i]
        if ch == "`":
            i += 1
        elif quote:
            quote = "" if ch == quote else quote
        elif ch in "\"'":
            quote = ch
        elif ch == ";" and (i == 0 or line[i - 1].isspace()):
            return line[:i]
        i += 1
    return line


def scan(name, text):
    bad = []
    for no, line in enumerate(text.splitlines(), 1):
        line = code(line)
        for en, pl in TR.findall(line):
            if not en.strip() or not pl.strip():
                bad.append(f"{name}:{no}: Tr() without one of the languages: {en or pl}")
            elif POLISH.search(en):
                bad.append(f"{name}:{no}: Polish text in the English place: {en}")
            elif sorted(re.findall(r"\{\d\}", en)) != sorted(re.findall(r"\{\d\}", pl)):
                bad.append(f"{name}:{no}: different placeholders: {en} / {pl}")
        rest = TR.sub("Tr()", line)
        if re.search(r"\bTr\(\s*[^)\s]", rest) and not re.search(r"\bTr\(en, pl\)", rest):
            bad.append(f"{name}:{no}: Tr() needs two texts: {rest.strip()[:90]}")
        for lit in re.findall(STR, rest):
            shown = SHOWS.search(rest) and re.search(r"[A-Za-z]{3}", lit)
            if (shown or POLISH.search(lit)) and lit not in SAME and not OPTION.match(lit.strip() or "x1"):
                bad.append(f"{name}:{no}: text outside Tr(): {lit}")
    return bad


def profiles(name):
    text = (ROOT / name).read_text(encoding="utf-8-sig")
    lines = [x for x in text.splitlines() if x.strip() and not x.startswith(";")]
    # the actions without the names of profiles and modes
    return [re.sub(r"^(\w+)\.[^=]*=", r"\1=", x) if re.match(r"^(K\d|[LRC])[.=]", x) else x.split("=")[0] if "=" in x else "[]" for x in lines], text


def selftest():
    """The scanner has to notice what it is here for."""
    assert scan("t", 'MsgBox("Saved to disk")') and scan("t", 'Toast(Tr("Saved", ""))') and scan("t", 'x := "Zażółć"')
    assert scan("t", 'Toast(Format(Tr("Saved {1}", "Zapisano"), n))') and scan("t", 'Toast(Tr("Saved"))')
    assert not scan("t", 'Toast(Tr("Saved", "Zapisano"))  ; "Zapisano" in a comment')


def main():
    selftest()
    bad, count = [], 0
    for name in ("macropad.ahk", "scripts/setup.ahk"):
        text = (ROOT / name).read_text(encoding="utf-8-sig")
        count += len(TR.findall(text))
        bad += scan(name, text)
    (pl, _), (en, en_text) = profiles("profiles.ini"), profiles("profiles.en.ini")
    if pl != en:
        bad.append("profiles.ini and profiles.en.ini do not do the same: " + "; ".join(f"{a} / {b}" for a, b in zip(pl, en) if a != b)[:300])
    if POLISH.search(en_text):
        bad.append("profiles.en.ini has Polish words")
    print("\n".join(bad) if bad else f"OK: {count} texts in both languages")
    return 1 if bad or count < 100 else 0


if __name__ == "__main__":
    sys.exit(main())
