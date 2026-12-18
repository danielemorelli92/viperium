#!/usr/bin/env python3
"""Read-only, standard-library lookup for the Viperium research archive."""
import argparse
import json
from pathlib import Path
import re
import sys
import unicodedata
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent
HEAD = re.compile(r'^#{1,6}\s+(.+?)\s*#*\s*$', re.M)
ID = re.compile(r'([a-z]+):([0-9]+)', re.I)
KINDS = {'item', 'quest', 'spell', 'map', 'npc', 'object', 'event', 'curseforge'}
LINK = re.compile(r'\]\(([^\s)]+)(?: +"[^"]*")?\)')


def norm(value):
    ascii_parts = unicodedata.normalize('NFKD', value.casefold())
    folded = ''.join(c for c in ascii_parts if not unicodedata.combining(c))
    return ' '.join(re.findall(r'[\w]+|\+', folded))


def slug(heading):
    return re.sub(r'[^\w -]', '', heading.casefold()).replace(' ', '-')


def open_target(target, relative=ROOT):
    raw_path, _, fragment = unquote(target).partition('#')
    path = (relative / raw_path).resolve()
    if not path.is_relative_to(ROOT) or not path.is_file():
        raise ValueError(f'missing/outside archive: {target}')
    if fragment and fragment not in {slug(h) for h in HEAD.findall(path.read_text(encoding='utf-8'))}:
        raise ValueError(f'missing anchor: {target}')
    return path


def load():
    data = json.loads((ROOT / 'index.json').read_text(encoding='utf-8'))
    return data, {r['path']: r for r in data['records']}


def check(data, records):
    errors = []
    statuses = data['lookup']['status_legend']
    concepts = data['lookup']['concepts']
    if len(records) != len(data['records']):
        errors.append('Duplicate research paths')
    if len({c['key'] for c in concepts}) != len(concepts):
        errors.append('Duplicate topic keys')
    helpers = {'README.md', 'SEARCH.md', 'index.json', 'search.py'}
    disk = {p.relative_to(ROOT).as_posix() for p in ROOT.rglob('*') if p.is_file()
            and '__pycache__' not in p.parts}
    if set(records) != disk - helpers:
        errors.append(f'Files vs index differ: {sorted(set(records) ^ (disk - helpers))}')
    for target, row in records.items():
        try:
            path = open_target(target)
            if path.suffix == '.json':
                json.loads(path.read_text(encoding='utf-8'))
            if any(not row.get(k, '').strip() for k in ('title', 'topic', 'scope', 'evidence', 'keywords')):
                raise ValueError('incomplete evidence metadata')
            if row.get('status') is not None and row['status'] not in statuses:
                raise ValueError('invalid status')
            if 'canonical' in row:
                canonical = open_target(row['canonical']).relative_to(ROOT).as_posix()
                if canonical not in records or 'canonical' in records[canonical] or row.get('status') != 'redirect':
                    raise ValueError('invalid compatibility pointer')
        except ValueError as exc:
            errors.append(f'{target}: {exc}')
    for row in concepts:
        try:
            dest = open_target(row['target']).relative_to(ROOT).as_posix()
            if dest not in records or 'canonical' in records[dest]:
                raise ValueError('lookup must point to a canonical research file')
            for ident in row['ids']:
                match = ID.fullmatch(ident)
                if not match or match[1] not in KINDS:
                    raise ValueError(f'invalid typed ID: {ident}')
                if not re.search(rf'\b{match[2]}\b', (ROOT / dest).read_text(encoding='utf-8')):
                    raise ValueError(f'ID missing in canonical text: {ident}')
        except ValueError as exc:
            errors.append(f'{row["key"]}: {exc}')
    for path in sorted(ROOT.rglob('*.md')):
        for target in LINK.findall(path.read_text(encoding='utf-8')):
            if target.startswith(('https://', 'http://', 'mailto:')):
                continue
            try:
                raw_path, _, fragment = unquote(target).partition('#')
                dest = (path.parent / raw_path).resolve() if raw_path else path
                if not dest.is_relative_to(ROOT.parent.parent) or not dest.is_file():
                    raise ValueError(f'broken repository link: {target}')
                if fragment:
                    content = dest.read_text(encoding='utf-8')
                    if dest.suffix == '.md' and fragment not in {slug(h) for h in HEAD.findall(content)}:
                        raise ValueError(f'missing heading anchor: {target}')
                    if re.fullmatch(r'L[0-9]+(?:-L[0-9]+)?', fragment):
                        if max(map(int, re.findall(r'[0-9]+', fragment))) > len(content.splitlines()):
                            raise ValueError(f'missing line anchor: {target}')
            except ValueError as exc:
                errors.append(f'{path.relative_to(ROOT)}: {exc}')
    return errors


def lookup(data, records, query, topic=None):
    n = norm(query)
    typed = ID.fullmatch(query.strip())
    needle = typed[2] if typed else n
    words = needle.split()
    matched = {}
    if not words:
        return []
    def add(target, mode, label, snippet=None):
        bare = target.split('#', 1)[0]
        row = records[bare]
        if topic and topic != row['topic']:
            return
        dest = row.get('canonical', target)
        key = dest.split('#', 1)[0]
        if key not in matched:
            item = {'match': mode, 'title': label, 'target': dest, 'topic': row['topic'],
                    'scope': records[key]['scope'], 'evidence': records[key]['evidence']}
            if snippet:
                item['excerpt'] = snippet
            matched[key] = item

    for c in data['lookup']['concepts']:
        names = {norm(x) for x in [c['label'], *c['aliases']]}
        if typed and query.casefold().strip() in c['ids']:
            add(c['target'], 'exact-id', c['label'])
        elif not typed and n in names:
            add(c['target'], 'exact-alias', c['label'])
        elif not typed and needle.isdecimal() and any(i.endswith(':'+needle) for i in c['ids']):
            add(c['target'], 'indexed-number', c['label'])

    def has(text):
        tokens = set(text.split())
        return all(w in tokens for w in words)

    for path, row in records.items():
        if not typed and n == norm(row['title']):
            add(path, 'exact-title', row['title'])
    for path, row in records.items():
        if has(norm(' '.join(row.get(k, '') for k in ('title','keywords','scope','evidence','path')))):
            add(path, 'untyped-mention' if typed else 'indexed-mention', row['title'])
    for path, row in records.items():
        if 'canonical' in row or (topic and topic != row['topic']):
            continue
        lines = (ROOT / path).read_text(encoding='utf-8').splitlines()
        for i, line in enumerate(lines, start=1):
            if has(norm(line)):
                add(path, 'untyped-mention' if typed else 'text-mention', row['title'],
                    f'L{i}: {line.strip()[:160]}')
                break
        else:
            if len(words) > 1 and has(norm(' '.join(lines))):
                add(path, 'document-mention', row['title'])
    return list(matched.values())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('query', nargs='*')
    parser.add_argument('--check', action='store_true', help='validate inventory, internal links and lookup IDs')
    parser.add_argument('--json', action='store_true', help='machine-readable results')
    parser.add_argument('--topic', choices=['archive', 'ecosystem', 'engineering','gear','guild','professions','progression'])
    parser.add_argument('--limit', type=int, default=8)
    args = parser.parse_args()
    if args.limit < 1:
        parser.error('--limit must be positive')
    data, records = load()
    if args.check:
        errors = check(data, records)
        if errors:
            print('\n'.join(errors), file=sys.stderr)
            return 2
        print(f'OK: {len(records)} research paths, {len(data["lookup"]["concepts"])} curated concepts.')
        return 0
    query = ' '.join(args.query).strip()
    if not norm(query):
        parser.error('enter a query or use --check')
    typed = ID.fullmatch(query)
    if typed and typed[1].casefold() not in KINDS:
        parser.error(f'unknown ID type: {typed[1]}')
    results = lookup(data, records, query, args.topic)
    if args.json:
        print(json.dumps({'query': query, 'count': len(results), 'results': results[:args.limit]}, ensure_ascii=False))
    elif not results:
        print('Not found in the research archive for this query; this does not establish absence in-game or in other sources.')
    else:
        for result in results[:args.limit]:
            print(f'[{result["match"]}] {result["title"]} → {result["target"]}')
            print(f'  {result["scope"]} | {result["evidence"]}')
            if 'excerpt' in result:
                print(f'  {result["excerpt"]}')
        if len(results) > args.limit:
            print(f'{len(results)-args.limit} additional result(s); increase --limit or narrow with --topic.')
    return 0 if results else 1


if __name__ == '__main__':
    sys.exit(main())
