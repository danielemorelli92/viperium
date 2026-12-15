import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/check_quest_coverage.py'
BUILD = '1.60.1.71346'


def item(value, **extra):
    return {'item': value, 'equipment': True, **extra}


def extract(rows, section='progression', **extra):
    return {'section': section, 'scope': 'equipment_only', 'build': BUILD,
            'provenance': 'synthetic', 'provenanceVerified': True,
            'license': 'synthetic fixture', 'reuseVerified': True,
            'quests': rows, **extra}


def quest(q, fixed=None, choice=None):
    return {'id': q, 'fixed': fixed, 'choice': choice}


class QuestCoverageCLI(unittest.TestCase):
    def run_cli(self, local, reference, code=0, section='progression', fmt='progression'):
        with tempfile.TemporaryDirectory() as tmp:
            a, b = Path(tmp) / 'local.json', Path(tmp) / 'ref.json'
            a.write_text(json.dumps(local), encoding='utf-8')
            b.write_text(json.dumps(reference), encoding='utf-8')
            result = subprocess.run([sys.executable, str(SCRIPT), '--catalogue', str(a),
                                     '--reference', str(b), '--section', section,
                                     '--local-format', fmt], capture_output=True, text=True)
        self.assertEqual(result.returncode, code, result.stderr + result.stdout)
        return json.loads(result.stdout) if code != 2 else result.stderr

    def test_missing_choice_despite_all_items_present(self):
        local = {'quests': [{'id': 1, 'choice': [11, 12, 13]}, {'id': 2, 'reward': [14]}]}
        ref = extract([quest(1, [], [item(i) for i in (11, 12, 13, 14)]), quest(2, [item(14)], [])])
        report = self.run_cli(local, ref, 1)
        self.assertEqual(report['item_ids']['matched'], 4)
        self.assertEqual(report['relations']['matched'], 4)
        self.assertEqual(report['relations']['missing'], [[1, 'choice', 14]])
        self.assertFalse(report['game_completeness_proven'])
        self.assertFalse(report['runtime_candidability_proven'])

    def test_type_mismatch(self):
        report = self.run_cli({'quests': [{'id': 1, 'reward': [11]}]},
                              extract([quest(1, [], [item(11)])]), 1)
        self.assertEqual(report['possible_reward_type_mismatches'], [[1, 'choice', 11]])
        self.assertEqual(report['empty_discrepancies'], [[1, 'fixed']])

    def test_unknown_not_empty(self):
        local = extract([quest(1, None, []), quest(2, [], [])])
        ref = extract([quest(1, [item(11)], []), quest(2, [item(11)], [])])
        report = self.run_cli(local, ref, 1, fmt='normalized')
        self.assertEqual(report['missing_with_unknown_local_type'], [[1, 'fixed', 11]])
        self.assertEqual(report['missing_with_explicit_local_empty'], [[2, 'fixed', 11]])
        self.assertEqual(report['empty_discrepancies'], [[2, 'fixed']])

    def test_duplicates_build_permission(self):
        local = {'quests': [{'id': 1, 'choice': [11, 11]}]}
        ref = extract([quest(1, [], [item(11), item(11)])], build='old', reuseVerified=False)
        report = self.run_cli(local, ref, 1)
        self.assertEqual(report['duplicates']['local_relations'][0]['count'], 2)
        self.assertEqual(report['duplicates']['reference_relations'][0]['count'], 2)
        self.assertEqual(report['verified_reference_relations']['reference_total'], 0)
        self.assertIn('reuse_unverified', report['reference_metadata_issues'])
        self.assertIn('build_unverified_or_different', report['reference_metadata_issues'])

    def test_sections_cannot_be_substituted(self):
        ref = extract([quest(1, [], [item(11)])], section='equipment_candidates')
        self.assertIn('cannot establish', self.run_cli({'quests': []}, ref, 2, section='equipment_candidates'))
        self.assertIn('section mismatch', self.run_cli(extract([]), ref, 2, fmt='normalized'))

    def test_normalized_candidate_match_not_runtime_proof(self):
        data = extract([quest(1, [], [item(11)])], section='equipment_candidates')
        report = self.run_cli(data, data, section='equipment_candidates', fmt='normalized')
        self.assertEqual(report['mutually_verified_relations']['matched'], 1)
        self.assertFalse(report['runtime_candidability_proven'])

    def test_progression_absence_even_empty_not_certified(self):
        report = self.run_cli({'quests': [{'id': 1, 'reward': [], 'choice': []}]}, extract([quest(1, [], [])]))
        self.assertEqual(report['local_unknown'], [[1, 'choice'], [1, 'fixed']])
        self.assertEqual(report['local_explicit_empty'], [])

    def test_reference_unknown_and_variant(self):
        report = self.run_cli({'quests': [{'id': 1, 'choice': [11]}]},
                              extract([quest(1, None, [item(11, variant='synthetic')])]), 1)
        self.assertEqual(report['reference_unknown'], [[1, 'fixed']])
        self.assertEqual(report['verified_reference_relations']['reference_total'], 0)

    def test_unknown_equipment_and_conflict(self):
        local = extract([quest(1, [], [item(11)])])
        ref = extract([quest(1, [], [item(11, equipment=False), item(12, equipment=None)])])
        report = self.run_cli(local, ref, 1, fmt='normalized')
        self.assertEqual(report['classification_discrepancies'], [[1, 'choice', 11]])
        self.assertEqual(report['verified_reference_relations']['reference_total'], 0)

    def test_invalid_id(self):
        self.assertIn('invalid ID', self.run_cli({'quests': [{'id': True}]}, extract([]), 2))

    def test_metadata_required(self):
        ref = extract([])
        del ref['reuseVerified']
        self.assertIn('invalid input', self.run_cli({'quests': []}, ref, 2))


if __name__ == '__main__':
    unittest.main()
