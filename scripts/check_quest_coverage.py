#!/usr/bin/env python3
"""Compare local quest reward records with explicitly scoped offline evidence."""
import argparse
from collections import Counter
import json
from pathlib import Path
import sys

BUILD = '1.60.1.71346'
KINDS = ('fixed', 'choice')
SECTIONS = ('progression', 'equipment_candidates')


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'duplicate JSON key: {key}')
        result[key] = value
    return result


def read(path):
    return json.loads(Path(path).read_text(encoding='utf-8'), object_pairs_hook=unique_object)


def positive_id(value):
    if type(value) is not int or not 0 < value <= 4294967295:
        raise ValueError(f'invalid ID: {value!r}')
    return value


def array(value):
    if not isinstance(value, list):
        raise ValueError('expected array')
    return value


def nonempty(value):
    return isinstance(value, str) and bool(value.strip())


def compare(actual, expected):
    actual, expected = set(actual), set(expected)
    return {'matched': len(actual & expected), 'reference_total': len(expected),
            'missing': sorted(expected - actual), 'local_only': sorted(actual - expected)}


def duplicates(counter):
    return [{'key': key, 'count': count} for key, count in sorted(counter.items()) if count > 1]


def progression(data):
    quests, relations, unknown = Counter(), Counter(), []
    for row in array(data['quests']):
        quest = positive_id(row['id'])
        quests[quest] += 1
        for field, kind in (('reward', 'fixed'), ('choice', 'choice')):
            if field not in row or row[field] is None:
                unknown.append((quest, kind))
                continue
            for item in array(row[field]):
                relations[(quest, kind, positive_id(item))] += 1
    # classIndex is an index, not a reward catalogue.
    return quests, relations, sorted(set(unknown))


def evidence_issues(row, build):
    issues = []
    if row.get('build') != build:
        issues.append('build_unverified_or_different')
    if row.get('provenanceVerified') is not True or not nonempty(row.get('provenance')):
        issues.append('provenance_unverified')
    if row.get('reuseVerified') is not True or not nonempty(row.get('license')):
        issues.append('reuse_unverified')
    return issues


def normalized(data, section, build):
    if data['section'] != section or section not in SECTIONS:
        raise ValueError('section mismatch')
    if data['scope'] not in ('all_item_rewards', 'equipment_only'):
        raise ValueError('unsupported scope')
    if not nonempty(data['build']) or type(data['reuseVerified']) is not bool:
        raise ValueError('explicit build and reuseVerified required')
    # Metadata describes this exact extract, not the current game.
    meta_issues = evidence_issues(data, build)
    quests, relations, verified, unknown, empty, gaps = Counter(), Counter(), set(), [], [], []
    verified_quests, verified_empty = set(), set()
    classifications = {}
    for row in array(data['quests']):
        quest = positive_id(row['id'])
        quests[quest] += 1
        issues = meta_issues + evidence_issues({**data, **row}, build)
        if issues:
            gaps.append({'quest': quest, 'issues': sorted(set(issues))})
        else:
            verified_quests.add(quest)
        for kind in KINDS:
            # null or omitted = unknown; [] = explicitly no items of this type in scope.
            values = row.get(kind)
            if values is None:
                unknown.append((quest, kind))
                continue
            if not array(values):
                empty.append((quest, kind))
                if not issues:
                    verified_empty.add((quest, kind))
            for entry in values:
                item = positive_id(entry['item'])
                key = (quest, kind, item)
                relations[key] += 1
                equipment = entry.get('equipment')
                if equipment is not None and type(equipment) is not bool:
                    raise ValueError('equipment must be boolean or null')
                classifications.setdefault(key, set()).add(equipment)
                entry_issues = issues + evidence_issues({**data, **row, **entry}, build)
                if equipment is None:
                    entry_issues.append('equipment_classification_unknown')
                if data['scope'] == 'equipment_only' and equipment is not True:
                    entry_issues.append('equipment_scope_unconfirmed')
                if entry.get('variant') is not None:
                    entry_issues.append('variant_not_comparable')
                if entry_issues:
                    gaps.append({'key': key, 'issues': sorted(set(entry_issues))})
                if not entry_issues:
                    verified.add(key)
    conflicts = sorted(key for key, values in classifications.items() if True in values and False in values)
    verified.difference_update(conflicts)
    return {'quests': quests, 'relations': relations, 'verified': verified,
            'unknown': sorted(set(unknown)), 'empty': sorted(set(empty)),
            'verified_empty': verified_empty, 'verified_quests': verified_quests,
            'gaps': gaps, 'meta_issues': meta_issues, 'conflicts': conflicts,
            'classifications': classifications}


def coverage(local, reference, build, section, local_format):
    ref = normalized(reference, section, build)
    if local_format == 'progression':
        if section != 'progression':
            raise ValueError('quest_progression cannot establish equipment candidate coverage')
        quests, actual, unknown = progression(local)
        local_empty, local_gaps, local_conflicts = [], [], []
        local_verified = None
        local_classifications = {}
    else:
        if local['scope'] != reference['scope']:
            raise ValueError('local/reference scope mismatch')
        norm = normalized(local, section, build)
        quests, actual, unknown = norm['quests'], norm['relations'], norm['unknown']
        local_empty, local_gaps, local_conflicts = norm['empty'], norm['gaps'], norm['conflicts']
        local_verified = norm['verified']
        local_classifications = norm['classifications']
    expected = ref['relations']
    # In a raw progression file even explicit empty arrays do not attest completeness.
    if local_format == 'progression':
        known_pairs = {r[:2] for r in actual}
        unknown = sorted(set(unknown) | {(q, k) for q in quests for k in KINDS
                                         if (q, k) not in known_pairs})
    observed_empty = set(local_empty)
    unknown_set = set(unknown)
    missing = set(expected) - set(actual)
    types = sorted((q, k, i) for q, k, i in missing
                   if any((q, other, i) in actual for other in KINDS if other != k))
    empty_conflicts = sorted({r[:2] for r in actual} & ref['verified_empty'] |
                             {r[:2] for r in ref['verified']} & observed_empty)
    classification_conflicts = sorted(k for k in set(local_classifications) & set(ref['classifications'])
                                      if (local_classifications[k] | ref['classifications'][k]) >= {True, False})
    return {
        'build': build, 'section': section, 'scope': reference['scope'],
        'local_format': local_format, 'game_completeness_proven': False,
        'runtime_candidability_proven': False, 'variant_coverage_proven': False,
        'local_build_attested': local_format == 'normalized' and local['build'] == build,
        'local_equipment_classification_available': local_format == 'normalized',
        'relation_measurement': 'typed ID presence; not eligibility or availability',
        'local_scope_verified': local_format == 'normalized',
        'quest_ids': compare(quests, ref['quests']),
        'item_ids': compare({r[2] for r in actual}, {r[2] for r in expected}),
        'relations': compare(actual, expected),
        'verified_reference_relations': compare(actual, ref['verified']),
        'mutually_verified_relations': (compare(local_verified, ref['verified'])
                                        if local_verified is not None else None),
        'missing_with_unknown_local_type': sorted(r for r in missing if r[:2] in unknown_set),
        'missing_with_explicit_local_empty': sorted(r for r in missing if r[:2] in observed_empty),
        'possible_reward_type_mismatches': types,
        'local_unknown': unknown, 'local_explicit_empty': local_empty,
        'reference_unknown': ref['unknown'], 'reference_explicit_empty': ref['empty'],
        'reference_verified_empty': sorted(ref['verified_empty']),
        'empty_discrepancies': empty_conflicts,
        'classification_discrepancies': classification_conflicts,
        'classification_conflicts': {'local': local_conflicts, 'reference': ref['conflicts']},
        'duplicates': {'local_quests': duplicates(quests), 'local_relations': duplicates(actual),
                       'reference_quests': duplicates(ref['quests']), 'reference_relations': duplicates(expected)},
        'reference_metadata_issues': ref['meta_issues'], 'reference_evidence_gaps': ref['gaps'],
        'local_metadata_issues': norm['meta_issues'] if local_format == 'normalized' else [],
        'local_evidence_gaps': local_gaps,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--catalogue', type=Path, default=Path(__file__).resolve().parents[1] / 'catalogues/quest_progression.json')
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--section', choices=SECTIONS, required=True)
    parser.add_argument('--local-format', choices=('progression', 'normalized'), default='progression')
    parser.add_argument('--build', default=BUILD)
    args = parser.parse_args()
    try:
        report = coverage(read(args.catalogue), read(args.reference), args.build, args.section, args.local_format)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        parser.exit(2, f'invalid input: {exc}\n')
    print(json.dumps(report, indent=2, ensure_ascii=False))
    issues = (report['relations']['missing'] or report['quest_ids']['missing']
              or any(report['duplicates'].values()) or report['reference_evidence_gaps']
              or report['reference_metadata_issues'] or report['local_metadata_issues']
              or report['local_evidence_gaps'] or report['reference_unknown']
              or report['empty_discrepancies'] or report['classification_discrepancies']
              or any(report['classification_conflicts'].values())
              or not report['quest_ids']['reference_total'])
    return 1 if issues else 0


if __name__ == '__main__':
    sys.exit(main())
