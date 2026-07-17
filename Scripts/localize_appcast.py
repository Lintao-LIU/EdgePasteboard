#!/usr/bin/env python3
"""Embed localized Markdown release notes in a Sparkle appcast."""

from __future__ import annotations

import argparse
import os
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

SPARKLE_NAMESPACE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
XML_NAMESPACE = "http://www.w3.org/XML/1998/namespace"
SUPPORTED_LANGUAGES = ("en", "zh-Hans", "zh-HK", "zh-TW")

ET.register_namespace("sparkle", SPARKLE_NAMESPACE)


def parse_notes(values: list[str]) -> dict[str, Path]:
    notes: dict[str, Path] = {}
    for value in values:
        language, separator, raw_path = value.partition("=")
        if not separator or not language or not raw_path:
            raise ValueError(f"invalid --notes value: {value!r}; expected LANGUAGE=PATH")
        if language in notes:
            raise ValueError(f"duplicate release notes language: {language}")
        notes[language] = Path(raw_path)

    actual = set(notes)
    expected = set(SUPPORTED_LANGUAGES)
    if actual != expected:
        missing = ", ".join(sorted(expected - actual)) or "none"
        unexpected = ", ".join(sorted(actual - expected)) or "none"
        raise ValueError(
            f"release notes languages must be exactly {', '.join(SUPPORTED_LANGUAGES)}; "
            f"missing: {missing}; unexpected: {unexpected}"
        )
    return notes


def load_notes(paths: dict[str, Path]) -> dict[str, str]:
    contents: dict[str, str] = {}
    for language in SUPPORTED_LANGUAGES:
        path = paths[language]
        try:
            content = path.read_text(encoding="utf-8")
        except OSError as error:
            raise ValueError(f"cannot read {language} release notes at {path}: {error}") from error
        if not content.strip():
            raise ValueError(f"{language} release notes are empty: {path}")
        contents[language] = content.rstrip() + "\n"
    return contents


def localize_appcast(appcast_path: Path, version: str, notes: dict[str, str]) -> None:
    try:
        tree = ET.parse(appcast_path)
    except (OSError, ET.ParseError) as error:
        raise ValueError(f"cannot parse appcast XML at {appcast_path}: {error}") from error

    version_tag = f"{{{SPARKLE_NAMESPACE}}}shortVersionString"
    matching_items = [
        item
        for item in tree.getroot().findall("./channel/item")
        if item.findtext(version_tag) == version
    ]
    if len(matching_items) != 1:
        raise ValueError(
            f"expected exactly one appcast item for version {version}, found {len(matching_items)}"
        )

    item = matching_items[0]
    existing_descriptions = [child for child in item if child.tag == "description"]
    insertion_index = min(
        (list(item).index(child) for child in existing_descriptions),
        default=next(
            (index for index, child in enumerate(item) if child.tag == "enclosure"),
            len(item),
        ),
    )
    for description in existing_descriptions:
        item.remove(description)

    for offset, language in enumerate(SUPPORTED_LANGUAGES):
        description = ET.Element(
            "description",
            {
                f"{{{SPARKLE_NAMESPACE}}}format": "markdown",
                f"{{{XML_NAMESPACE}}}lang": language,
            },
        )
        description.text = notes[language]
        item.insert(insertion_index + offset, description)

    _write_atomically(tree, appcast_path)
    validate_localizations(appcast_path, version, notes)


def validate_localizations(appcast_path: Path, version: str, notes: dict[str, str]) -> None:
    tree = ET.parse(appcast_path)
    version_tag = f"{{{SPARKLE_NAMESPACE}}}shortVersionString"
    item = next(
        (
            candidate
            for candidate in tree.getroot().findall("./channel/item")
            if candidate.findtext(version_tag) == version
        ),
        None,
    )
    if item is None:
        raise ValueError(f"localized appcast no longer contains version {version}")

    descriptions = [child for child in item if child.tag == "description"]
    languages = [description.get(f"{{{XML_NAMESPACE}}}lang") for description in descriptions]
    if languages != list(SUPPORTED_LANGUAGES):
        raise ValueError(f"localized descriptions have unexpected language order: {languages}")
    for description, language in zip(descriptions, SUPPORTED_LANGUAGES, strict=True):
        if description.get(f"{{{SPARKLE_NAMESPACE}}}format") != "markdown":
            raise ValueError(f"{language} description is not marked as Markdown")
        if description.text != notes[language]:
            raise ValueError(f"{language} description content changed during XML serialization")


def _write_atomically(tree: ET.ElementTree, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    original_mode = path.stat().st_mode
    file_descriptor, temporary_name = tempfile.mkstemp(
        prefix=f".{path.name}.",
        suffix=".tmp",
        dir=path.parent,
    )
    try:
        with os.fdopen(file_descriptor, "wb") as output:
            tree.write(output, encoding="utf-8", xml_declaration=True)
        os.chmod(temporary_name, original_mode)
        os.replace(temporary_name, path)
    except BaseException:
        try:
            os.unlink(temporary_name)
        except FileNotFoundError:
            pass
        raise


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--appcast", required=True, type=Path)
    parser.add_argument("--version", required=True)
    parser.add_argument(
        "--validate-only",
        action="store_true",
        help="validate existing localized descriptions without modifying the appcast",
    )
    parser.add_argument(
        "--notes",
        action="append",
        default=[],
        metavar="LANGUAGE=PATH",
        help="localized Markdown file; pass once for every supported language",
    )
    arguments = parser.parse_args()

    try:
        note_paths = parse_notes(arguments.notes)
        note_contents = load_notes(note_paths)
        if arguments.validate_only:
            validate_localizations(arguments.appcast, arguments.version, note_contents)
        else:
            localize_appcast(arguments.appcast, arguments.version, note_contents)
    except ValueError as error:
        parser.error(str(error))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
