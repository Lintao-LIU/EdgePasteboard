#!/usr/bin/env python3

from __future__ import annotations

import importlib.util
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

SCRIPT_PATH = Path(__file__).with_name("localize_appcast.py")
SPEC = importlib.util.spec_from_file_location("localize_appcast", SCRIPT_PATH)
assert SPEC is not None and SPEC.loader is not None
LOCALIZER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(LOCALIZER)


class LocalizeAppcastTests(unittest.TestCase):
    def test_replaces_description_with_four_explicit_languages(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            appcast = Path(directory) / "appcast.xml"
            appcast.write_text(
                """<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
  <channel><item>
    <title>0.2.0</title>
    <sparkle:shortVersionString>0.2.0</sparkle:shortVersionString>
    <description sparkle:format="markdown">old notes</description>
    <enclosure url="https://example.invalid/update.zip" sparkle:edSignature="archive-signature" />
  </item></channel>
</rss>
<!-- sparkle-signatures: obsolete-signature -->
""",
                encoding="utf-8",
            )
            notes = {
                language: f"# {language}\n\nRelease notes for <{language}> & friends.\n"
                for language in LOCALIZER.SUPPORTED_LANGUAGES
            }

            LOCALIZER.localize_appcast(appcast, "0.2.0", notes)

            tree = ET.parse(appcast)
            item = tree.getroot().find("./channel/item")
            assert item is not None
            descriptions = item.findall("description")
            xml_language = "{http://www.w3.org/XML/1998/namespace}lang"
            sparkle_format = (
                "{http://www.andymatuschak.org/xml-namespaces/sparkle}format"
            )
            self.assertEqual(
                [description.get(xml_language) for description in descriptions],
                list(LOCALIZER.SUPPORTED_LANGUAGES),
            )
            self.assertTrue(all(description.get(sparkle_format) == "markdown" for description in descriptions))
            self.assertEqual(
                item.find("enclosure").get(
                    "{http://www.andymatuschak.org/xml-namespaces/sparkle}edSignature"
                ),
                "archive-signature",
            )
            self.assertNotIn("obsolete-signature", appcast.read_text(encoding="utf-8"))

    def test_rejects_missing_language(self) -> None:
        with self.assertRaisesRegex(ValueError, "missing: zh-TW"):
            LOCALIZER.parse_notes(
                ["en=en.md", "zh-Hans=zh-Hans.md", "zh-HK=zh-HK.md"]
            )

    def test_rejects_unknown_version(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            appcast = Path(directory) / "appcast.xml"
            appcast.write_text("<rss><channel /></rss>", encoding="utf-8")
            notes = {language: "notes\n" for language in LOCALIZER.SUPPORTED_LANGUAGES}
            with self.assertRaisesRegex(ValueError, "found 0"):
                LOCALIZER.localize_appcast(appcast, "0.2.0", notes)


if __name__ == "__main__":
    unittest.main()
