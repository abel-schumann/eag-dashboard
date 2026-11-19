"""Offline tests for exact DSD matching and fail-closed version updates."""
import copy
import unittest
from update_catalog import apply_pins, parse_structure, update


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

    def test_sdmx_json_2_data_constraints(self):
        data = self.fixture()
        region = data.pop("contentConstraints")[0]["cubeRegions"][0]
        data["dataConstraints"] = [
            {"role": "Allowed", "cubeRegions": [{"include": True, "keyValues": [
                {"id": "SEX", "values": [{"value": "_T"}, {"value": "F"}]}]}]},
            {"role": "Actual", "cubeRegions": [{"include": True, "keyValues": [
                {"id": k["id"], "values": [{"value": v} for v in k["values"]]} if "values" in k else k
                for k in region["keyValues"]]}]}]
        entry, areas = parse_structure(data, "FLOW", "1.1", "AG")
        self.assertEqual(list(entry["codes"]["SEX"]), ["_T"])
        self.assertEqual(areas, {"DEU": "Germany"})

    def test_wrong_dsd_and_missing_constraints_fail(self):
        for key in ("dataStructures", "contentConstraints"):
            data = self.fixture()
            data[key] = []
            with self.assertRaises(ValueError):
                parse_structure(data, "FLOW", "1.1", "AG")

    def client(self, data):
        class Client:
            def __init__(self):
                self.urls = []
            def get(self, url):
                self.urls.append(url)
                return data
        return Client()

    def catalog(self, **flow):
        entry = {"id": "FLOW", "version": "1.0", "dims": ["REF_AREA", "SEX"],
                 "codes": {"SEX": {"_T": "Total"}}}
        entry.update(flow)
        return {"SDMX_BASE": "https://example.org", "AGENCY": "AG", "AREA_NAMES": {},
                "FLOWS": {"flow": entry}}

    def test_version_updates_replace_metadata_together(self):
        catalog = self.catalog()
        changes, held = update(catalog, self.client(self.fixture()))
        self.assertEqual(changes[0]["latest"], "1.1")
        self.assertEqual(held, [])
        self.assertEqual(catalog["FLOWS"]["flow"]["dims"], ["REF_AREA", "SEX"])
        self.assertEqual(catalog["FLOWS"]["flow"]["version"], "1.1")

    def test_shape_changes_are_held_until_accepted(self):
        data = self.fixture()
        # SEX had one code; the new version publishes two, so unpinned queries would mix them.
        data["contentConstraints"][0]["cubeRegions"][0]["keyValues"][0]["values"] = ["_T", "F"]
        catalog = self.catalog()
        before = copy.deepcopy(catalog["FLOWS"]["flow"])
        changes, held = update(catalog, self.client(data))
        self.assertEqual(changes, [])
        self.assertEqual(held[0]["flow"], "flow")
        self.assertIn("SEX gained codes", held[0]["reasons"][0])
        self.assertEqual(catalog["FLOWS"]["flow"], before)
        self.assertEqual(catalog["HELD_UPDATES"], held)
        changes, held = update(catalog, self.client(data), accept={"flow"})
        self.assertEqual(catalog["FLOWS"]["flow"]["version"], "1.1")
        self.assertEqual(held, [])

    def test_lost_codes_and_dimension_order_are_held(self):
        catalog = self.catalog(codes={"SEX": {"_T": "Total", "M": "Male", "F": "Female"}})
        _, held = update(catalog, self.client(self.fixture()))
        self.assertIn("SEX lost 2 of 3 codes", held[0]["reasons"][0])
        catalog = self.catalog(dims=["SEX", "REF_AREA"])
        _, held = update(catalog, self.client(self.fixture()))
        self.assertIn("dimension order changed", held[0]["reasons"])

    def test_bundled_pin_moves_a_published_catalog_back(self):
        # Deployed generation is on 1.1 with no pin; the code's catalog pins 1.0.
        data = self.fixture()
        data["dataflows"].insert(0, dict(data["dataflows"][0], version="1.0"))
        data["contentConstraints"][0]["cubeRegions"][0]["keyValues"][0]["values"] = ["_T", "F"]
        published = self.catalog(version="1.1")
        bundled = self.catalog(pinned_version="1.0", pin_reason="1.1 lacks detail")
        apply_pins(published, bundled)
        changes, held = update(published, self.client(data), refresh=True)
        flow = published["FLOWS"]["flow"]
        self.assertEqual((flow["version"], flow["pinned_version"]), ("1.0", "1.0"))
        self.assertEqual(changes[0]["latest"], "1.0")          # not held despite new codes
        self.assertTrue(all(h["reasons"][0].startswith("pinned") for h in held))
        apply_pins(published, self.catalog())                 # pin removed in the code
        self.assertNotIn("pinned_version", published["FLOWS"]["flow"])

    def test_pinned_version_is_kept_and_reported(self):
        data = self.fixture()
        # The same fixture serves the "latest" listing (last entry per id wins → 1.1)
        # and the pinned 1.0 structure request.
        data["dataflows"].insert(0, dict(data["dataflows"][0], version="1.0"))
        catalog = self.catalog(pinned_version="1.0", pin_reason="1.1 lacks country detail")
        client = self.client(data)
        changes, held = update(catalog, client, refresh=True)
        self.assertEqual(changes, [])
        self.assertTrue(any(url.endswith("/FLOW/1.0?references=all") for url in client.urls))
        flow = catalog["FLOWS"]["flow"]
        self.assertEqual((flow["version"], flow["pinned_version"]), ("1.0", "1.0"))
        self.assertEqual(flow["pin_reason"], "1.1 lacks country detail")
        self.assertEqual(held[0]["latest"], "1.1")
        self.assertIn("pinned", held[0]["reasons"][0])


if __name__ == "__main__":
    unittest.main()
