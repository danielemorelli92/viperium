#!/usr/bin/env python3
"""Compare local dungeon JSON with an offline, normalized reference (ID level only)."""
import argparse
from collections import Counter
import json
from pathlib import Path
import sys

BUILD = '1.60.1.71346'


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'duplicate JSON key: {key}')
        result[key] = value
    return result


def read(path):
    return json.loads(Path(path).read_text(encoding='utf-8'), object_pairs_hook=unique_object)


def item_id(value):
    if type(value) is not int or not 0 < value <= 4294967295:
        raise ValueError(f'invalid ID: {value!r}')
    return value


def relation(instance, kind, source, item):
    if not isinstance(instance, str) or not instance:
        raise ValueError('missing instance key')
    if kind not in ('boss', 'container', 'zone'):
        raise ValueError(f'unsupported source kind: {kind}')
    if kind == 'zone' and source != 1:
        raise ValueError('zone source must be 1 (catalogue sentinel)')
    return instance, kind, item_id(source), item_id(item)


def coverage(local, reference, build):
    actual, equip, expected, ref_equip = Counter(), Counter(), Counter(), Counter()
    orphans, evidence_gaps, variants = [], [], []
    labels = {'boss': set(), 'container': set()}
    for instance, entry in local['instances'].items():
        for kind, field in (('boss', 'bosses'), ('container', 'containers')):
            for source, items in entry.get(field, {}).items():
                if not source.isdecimal() or str(int(source)) != source:
                    raise ValueError(f'invalid source key: {source}')
                source_id = item_id(int(source))
                labels[kind].add(source_id)
                for item in items:
                    actual[relation(instance, kind, source_id, item)] += 1
        for item in entry.get('zoneDrops', []):
            actual[relation(instance, 'zone', 1, item)] += 1
        for item in entry.get('equipment', []):
            equip[(instance, item_id(item))] += 1
    local_pairs = {(r[0], r[3]) for r in actual}
    for pair in sorted(set(equip) - local_pairs):
        orphans.append({'kind': 'equipment_without_drop', 'key': pair})
    for kind, field in (('boss', 'bossNames'), ('container', 'containerNames')):
        named = {item_id(int(s)) for s in local.get(field, {})}
        for source in sorted(named - labels[kind]):
            orphans.append({'kind': 'unused_label', 'key': (kind, source)})
        for source in sorted(labels[kind] - named):
            orphans.append({'kind': 'missing_label', 'key': (kind, source)})

    verified, verified_equip = set(), set()
    classifications = {}
    for index, row in enumerate(reference['relations']):
        key = relation(row['instance'], row['kind'], row['source'], row['item'])
        expected[key] += 1
        equipment = row.get('equipment')
        if equipment is not None and type(equipment) is not bool:
            raise ValueError('equipment must be boolean or null')
        pair = (key[0], key[3])
        if equipment is not None:
            classifications.setdefault(pair, set()).add(equipment)
        if equipment is True:
            ref_equip[pair] += 1
        issues = []
        if row.get('build') != build:
            issues.append('build_unverified_or_different')
        if row.get('provenanceVerified') is not True or not row.get('provenance'):
            issues.append('provenance_unverified')
        if row.get('reuseVerified') is not True or not row.get('license'):
            issues.append('reuse_unverified')
        if equipment is None:
            issues.append('equipment_classification_unknown')
        if row.get('variant') is not None:
            variants.append({'index': index, 'key': key, 'variant': row['variant']})
        if issues:
            evidence_gaps.append({'index': index, 'key': key, 'issues': issues})
        if not any(i != 'equipment_classification_unknown' for i in issues):
            verified.add(key)
            if equipment is True:
                verified_equip.add(pair)

    def compare(observed, target):
        observed, target = set(observed), set(target)
        return {'matched': len(observed & target), 'reference_total': len(target),
                'missing': sorted(target - observed), 'local_only': sorted(observed - target)}

    def duplicates(counter):
        return [{'key': key, 'count': count} for key, count in sorted(counter.items()) if count > 1]

    discrepancies = []
    for pair, values in sorted(classifications.items()):
        if len(values) > 1:
            discrepancies.append({'key': pair, 'kind': 'conflicting_reference_classification'})
        elif values == {False} and pair in equip:
            discrepancies.append({'key': pair, 'kind': 'local_equipment_reference_non_equipment'})

    return {
        'build': build, 'scope': 'reference-relative; ID-level only',
        'game_completeness_proven': False,
        'relations': compare(actual, expected),
        'item_ids': compare({r[3] for r in actual}, {r[3] for r in expected}),
        'equipment_by_instance': compare(equip, ref_equip),
        'verified_reference_relations': compare(actual, verified),
        'verified_reference_equipment': compare(equip, verified_equip),
        'duplicates': {'local_relations': duplicates(actual), 'local_equipment': duplicates(equip),
                       'reference_relations': duplicates(expected)},
        'orphans': orphans, 'classification_discrepancies': discrepancies,
        'reference_evidence_gaps': evidence_gaps,
        'reference_variants_not_comparable': variants,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--catalogue', type=Path, default=Path(__file__).resolve().parents[1] / 'catalogues/dungeons.json')
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--build', default=BUILD)
    args = parser.parse_args()
    try:
        report = coverage(read(args.catalogue), read(args.reference), args.build)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        parser.exit(2, f'invalid input: {exc}\n')
    print(json.dumps(report, indent=2, ensure_ascii=False))
    issues = (report['relations']['missing'] or report['equipment_by_instance']['missing']
              or any(report['duplicates'].values()) or report['orphans']
              or report['classification_discrepancies'] or report['reference_evidence_gaps']
              or report['reference_variants_not_comparable']
              or not report['relations']['reference_total'])
    return 1 if issues else 0


if __name__ == '__main__':
    sys.exit(main())
