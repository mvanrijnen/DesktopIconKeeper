"""Keeps lang/en.po (the English UI catalogue) in step with the Dutch resourcestrings in src/**/*.pas.

    python tools/i18n.py update   adds new texts (empty msgstr), drops texts that no longer exist
    python tools/i18n.py check    exits 1 when a text has no English translation

The msgid is the Dutch source text exactly as Delphi sees it ('' -> '). IconKeeper.Core.Lang reads the
catalogue at runtime; DesktopIconKeeper.Version.rc embeds it as RCDATA LANG_EN.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PO = os.path.join(ROOT, 'lang', 'en.po')
HEADER = ('# English UI texts for DesktopIconKeeper. The msgid is the Dutch source text.\n'
          '# Maintained with tools/i18n.py (update/check); embedded via DesktopIconKeeper.Version.rc.\n'
          'msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n"Language: en\\n"\n')


def source_texts():
    """{dutch text: [unit names]} from every resourcestring block."""
    texts = {}
    for path in sorted(glob.glob(os.path.join(ROOT, 'src', '**', '*.pas'), recursive=True)):
        with open(path, encoding='utf-8-sig') as f:
            text = f.read().replace('\r\n', '\n')
        unit = os.path.splitext(os.path.basename(path))[0]
        for block in re.findall(r'^resourcestring\n(.*?)(?=\n\S)', text, re.S | re.M):
            for literal in re.findall(r"^\s+rs\w+ = '((?:[^']|'')*)';", block, re.M):
                texts.setdefault(literal.replace("''", "'"), []).append(unit)
    return texts


def escape(text):
    return text.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')


def unescape(text):
    return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t', 'r': '\r'}.get(m.group(1), m.group(1)), text)


def read_po():
    entries = {}
    if not os.path.exists(PO):
        return entries
    with open(PO, encoding='utf-8-sig') as f:
        content = f.read()
    for msgid, msgstr in re.findall(r'^msgid "((?:[^"\\]|\\.)*)"\nmsgstr "((?:[^"\\]|\\.)*)"', content, re.M):
        if msgid:
            entries[unescape(msgid)] = unescape(msgstr)
    return entries


def write_po(texts, entries):
    parts = [HEADER]
    for dutch in sorted(texts, key=str.lower):
        parts.append('\n#: ' + ' '.join(sorted(set(texts[dutch]))) + '\n'
                     + 'msgid "' + escape(dutch) + '"\nmsgstr "' + escape(entries.get(dutch, '')) + '"\n')
    os.makedirs(os.path.dirname(PO), exist_ok=True)
    with open(PO, 'w', encoding='utf-8', newline='\n') as f:
        f.write(''.join(parts))


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else 'check'
    texts = source_texts()
    entries = read_po()
    if command == 'update':
        write_po(texts, entries)
        print(f'{len(texts)} texts, {sum(1 for t in texts if not entries.get(t))} without a translation')
        return 0
    missing = [t for t in texts if not entries.get(t)]
    for text in missing:
        print('missing:', text)
    if missing:
        return 1
    print(f'{len(texts)} texts, all translated')
    return 0


if __name__ == '__main__':
    sys.exit(main())
