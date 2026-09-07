"""Offline tests for exact DSD matching and fail-closed version updates."""
import copy
import unittest
from update_catalog import parse_structure, update


class CatalogTests(unittest.TestCase):
    def fixture(self):
        return {
            "dataflows": [{"id": "FLOW", "version": "1.1", "agencyID": "AG",
                           "structure": "urn:DataStructure=AG:DSD(2.0)"}],
            "dataStructures": [{"id": "DSD", "version": "2.0", "agencyID": "AG",
                "dataStructureComponents": {"dimensionList": {"dimensions": [
                    {"id": "SEX", "position": 2, "localRepresentation": {"enumeration": "urn:Codelist=AG:SEX(1.0)"}},
                    {"id": "REF_AREA", "position": 1, "localRepresentation": {"enumeration": "urn:Codelist=AG:AREA(1.0)"}}]}}}],
            "codelists": [{"id": "SEX", "agencyID": "AG", "version": "1.0",
                           "codes": [{"id": "_T"}, {"id": "F"}]},
                          {"id": "AREA", "agencyID": "AG", "version": "1.0",
                           "codes": [{"id": "DEU", "name": "Germany"}]}],
            "contentConstraints": [{"type": "Actual", "cubeRegions": [{"isIncluded": True,
                "keyValues": [{"id": "SEX", "values": ["_T"]},
                              {"id": "REF_AREA", "values": ["DEU"]},
                              {"id": "TIME_PERIOD", "timeRange": {}}]}]}]}

    def test_order_and_content_constraints(self):
        entry, areas = parse_structure(self.fixture(), "FLOW", "1.1", "AG")
        self.assertEqual(entry["dims"], ["REF_AREA", "SEX"])
        self.assertEqual(list(entry["codes"]["SEX"]), ["_T"])
        self.assertEqual(areas, {"DEU": "Germany"})

    def test_wrong_dsd_and_missing_constraints_fail(self):
        for key in ("dataStructures", "contentConstraints"):
            data = self.fixture()
            data[key] = []
            with self.assertRaises(ValueError):
                parse_structure(data, "FLOW", "1.1", "AG")

    def test_version_updates_replace_metadata_together(self):
        data = self.fixture()
        class Client:
            def get(self, url):
                return data
        catalog = {"SDMX_BASE": "https://example.org", "AGENCY": "AG", "AREA_NAMES": {},
                   "FLOWS": {"flow": {"id": "FLOW", "version": "1.0", "dims": ["OLD"]}}}
        changes = update(catalog, Client())
        self.assertEqual(changes[0]["latest"], "1.1")
        self.assertEqual(catalog["FLOWS"]["flow"]["dims"], ["REF_AREA", "SEX"])
        self.assertEqual(catalog["FLOWS"]["flow"]["version"], "1.1")


if __name__ == "__main__":
    unittest.main()
