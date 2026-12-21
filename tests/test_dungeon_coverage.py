import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/check_dungeon_coverage.py'


def local():
    return {'instances': {'wailingCaverns': {'bosses': {'3673': [5970]}, 'equipment': [5970]}},
            'bossNames': {'3673': 'Synthetic boss A'}, 'quests': []}


def row(source=3673, **changes):
    data = dict(instance='wailingCaverns', kind='boss', source=source, item=5970,
                equipment=True, build='1.60.1.71346', provenance='synthetic fixture',
                provenanceVerified=True, license='synthetic fixture', reuseVerified=True)
    data.update(changes)
    return data


class CoverageCLI(unittest.TestCase):
    def run_cli(self, catalogue, rows):
        with tempfile.TemporaryDirectory() as tmp:
            a, b = Path(tmp) / 'local.json', Path(tmp) / 'reference.json'
            a.write_text(json.dumps(catalogue), encoding='utf-8')
            b.write_text(json.dumps({'relations': rows}), encoding='utf-8')
            result = subprocess.run([sys.executable, str(SCRIPT), '--catalogue', str(a),
                                     '--reference', str(b)], capture_output=True, text=True)
            return result.returncode, json.loads(result.stdout)

    def test_same_item_two_sources_one_missing(self):
        code, report = self.run_cli(local(), [row(), row(3674)])
        self.assertEqual(code, 1)
        self.assertEqual(report['item_ids']['matched'], 1)
        self.assertEqual(report['item_ids']['missing'], [])
        self.assertEqual(report['relations']['matched'], 1)
        self.assertEqual(report['relations']['reference_total'], 2)
        self.assertEqual(report['relations']['missing'], [['wailingCaverns', 'boss', 3674, 5970]])

    def test_two_sources_present(self):
        catalogue = local()
        catalogue['instances']['wailingCaverns']['bosses']['3674'] = [5970]
        catalogue['bossNames']['3674'] = 'Synthetic boss B'
        code, report = self.run_cli(catalogue, [row(), row(3674)])
        self.assertEqual(code, 0)
        self.assertEqual(report['relations']['matched'], 2)
        self.assertFalse(report['game_completeness_proven'])

    def test_duplicates_orphans_and_evidence(self):
        catalogue = local()
        catalogue['instances']['wailingCaverns']['bosses']['3673'].append(5970)
        catalogue['instances']['wailingCaverns']['equipment'].append(999)
        code, report = self.run_cli(catalogue, [row(), row(build=None, provenanceVerified=False,
                                                       reuseVerified=False, variant='synthetic-variant')])
        self.assertEqual(code, 1)
        self.assertEqual(report['duplicates']['local_relations'][0]['count'], 2)
        self.assertEqual(report['duplicates']['reference_relations'][0]['count'], 2)
        self.assertEqual(report['orphans'][0]['kind'], 'equipment_without_drop')
        self.assertEqual(len(report['reference_evidence_gaps'][0]['issues']), 3)
        self.assertEqual(len(report['reference_variants_not_comparable']), 1)

    def test_classification_discrepancy(self):
        code, report = self.run_cli(local(), [row(equipment=False)])
        self.assertEqual(code, 1)
        self.assertEqual(report['classification_discrepancies'][0]['kind'],
                         'local_equipment_reference_non_equipment')

    def test_zone_and_container_do_not_collapse(self):
        catalogue = local()
        entry = catalogue['instances']['wailingCaverns']
        entry['zoneDrops'] = [5970]
        entry['containers'] = {'3673': [5970]}
        catalogue['containerNames'] = {'3673': 'Synthetic container'}
        code, report = self.run_cli(catalogue, [row(), row(kind='zone', source=1), row(kind='container')])
        self.assertEqual(code, 0)
        self.assertEqual(report['relations']['matched'], 3)


if __name__ == '__main__':
    unittest.main()
