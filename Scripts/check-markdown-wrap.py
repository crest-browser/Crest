#!/usr/bin/env python3
"""Keep the repository's Markdown unwrapped.

Each paragraph, list item and blockquote paragraph is one source line that
editors soft-wrap, so changing a sentence never reflows the lines around it.
The check fails when a paragraph continues onto the next line; `--fix` joins
those lines. Code, tables, front matter, HTML and JSX, link definitions and
hard line breaks are left as they are.
"""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import re
import subprocess
import sys


REPOSITORY_ROOT = Path(
    os.environ.get(
        "CREST_MARKDOWN_REPOSITORY_ROOT",
        Path(__file__).resolve().parent.parent,
    )
)
MARKDOWN_PATTERNS = ("*.md", "*.mdx")

QUOTE_PREFIX = re.compile(r"^(?:[ ]{0,3}>[ ]?)+")
LIST_MARKER = re.compile(r"^([ ]*)([-*+]|\d{1,9}[.)])([ ]+|$)")
FENCE_OPEN = re.compile(r"^[ ]*(`{3,}|~{3,})")
ATX_HEADING = re.compile(r"^[ ]{0,3}#{1,6}(?:[ ]|$)")
THEMATIC_OR_SETEXT = re.compile(r"^[ ]{0,3}(?:(?:[-*_][ ]*){3,}|=+[ ]*|-+[ ]*)$")
TABLE_DELIMITER = re.compile(r"^[ ]*\|?[ ]*:?-+:?[ ]*(?:\|[ ]*:?-+:?[ ]*)+\|?[ ]*$|^[ ]*\|[ ]*:?-+:?[ ]*\|?[ ]*$")
LINK_DEFINITION = re.compile(r"^[ ]{0,3}\[[^\]]+\]:")
AUTOLINK = re.compile(r"^<(?:[A-Za-z][A-Za-z0-9+.-]{1,31}:[^\s<>]*|[^\s<>@]+@[^\s<>]+)>")
RAW_HTML_OPEN = re.compile(r"^[ ]{0,3}<(script|pre|style|textarea)(?:[\s>]|$)", re.IGNORECASE)


# MARK: - Lines


class Line:
    """One source line split into its blockquote prefix and its content."""

    def __init__(self, text: str) -> None:
        match = QUOTE_PREFIX.match(text)
        self.text = text
        self.prefix = match.group(0) if match else ""
        self.content = text[len(self.prefix):]
        self.depth = self.prefix.count(">")

    @property
    def is_blank(self) -> bool:
        return not self.content.strip()

    @property
    def indent(self) -> int:
        return len(self.content) - len(self.content.lstrip(" "))

    @property
    def body(self) -> str:
        """The content after its indentation and any list marker."""
        match = LIST_MARKER.match(self.content)
        return self.content[match.end():] if match else self.content.lstrip(" ")

    @property
    def list_content_indent(self) -> int | None:
        match = LIST_MARKER.match(self.content)
        if not match:
            return None
        return match.end() if match.group(3) else match.end() + 1

    @property
    def fence(self) -> str | None:
        match = FENCE_OPEN.match(self.body)
        return match.group(1) if match else None

    @property
    def opens_comment(self) -> bool:
        start = self.content.find("<!--")
        return start >= 0 and "-->" not in self.content[start + 4:]

    @property
    def opens_raw_html(self) -> str | None:
        match = RAW_HTML_OPEN.match(self.content)
        if not match:
            return None
        tag = match.group(1).lower()
        return None if f"</{tag}>" in self.content.lower() else tag

    @property
    def starts_markup(self) -> bool:
        """Whether the line opens HTML, JSX or an MDX expression."""
        body = self.body
        if body.startswith("<"):
            return not AUTOLINK.match(body)
        return body.startswith("{")

    @property
    def is_table_row(self) -> bool:
        return self.body.startswith("|") or bool(TABLE_DELIMITER.match(self.content))

    @property
    def is_hard_break(self) -> bool:
        return self.content.endswith("  ") or self.content.endswith("\\")

    @property
    def starts_block(self) -> bool:
        """Whether the line starts a new block rather than continuing a paragraph."""
        content = self.content
        body = self.body
        return (
            self.is_blank
            or LIST_MARKER.match(content) is not None
            or ATX_HEADING.match(content) is not None
            or THEMATIC_OR_SETEXT.match(content) is not None
            or LINK_DEFINITION.match(content) is not None
            or self.is_table_row
            or self.fence is not None
            or self.starts_markup
            or body.startswith(":::")
            or body.startswith(">")
            or body.startswith("import ")
            or body.startswith("export ")
        )

    @property
    def continues_paragraph(self) -> bool:
        """Whether the line holds paragraph text that the next line may continue."""
        if self.is_blank or self.is_hard_break or not self.body.strip():
            return False
        content = self.content
        return not (
            ATX_HEADING.match(content)
            or THEMATIC_OR_SETEXT.match(content)
            or LINK_DEFINITION.match(content)
            or self.is_table_row
            or self.fence is not None
            or self.starts_markup
            or self.body.startswith(":::")
        )

    def joins(self, following: "Line") -> bool:
        if not self.continues_paragraph or following.starts_block:
            return False
        return following.depth in (0, self.depth)

    def joined(self, following: "Line") -> "Line":
        return Line(f"{self.text.rstrip()} {following.content.strip()}")


# MARK: - Documents


class Document:
    """A Markdown file and the unwrapped form of its paragraphs."""

    def __init__(self, path: Path, text: str) -> None:
        self.path = path
        self.text = text

    @classmethod
    def read(cls, path: Path) -> "Document":
        return cls(path, path.read_text(encoding="utf-8"))

    @property
    def unwrapped(self) -> str:
        lines = [Line(text) for text in self.text.split("\n")]
        output: list[Line] = []
        index = self._front_matter_end(lines, output)
        # Content indents of the list items still open, innermost last.
        list_indents: list[int] = []
        at_block_start = True
        while index < len(lines):
            line = lines[index]
            if line.is_blank:
                output.append(line)
                at_block_start = True
                index += 1
                continue
            if line.fence is not None:
                index = self._copy_fence(lines, index, output)
                at_block_start = True
                continue
            if line.opens_comment or line.opens_raw_html:
                index = self._copy_raw(lines, index, output)
                at_block_start = True
                continue
            content_indent = line.list_content_indent
            if at_block_start or content_indent is not None:
                while list_indents and list_indents[-1] > line.indent:
                    list_indents.pop()
                container = list_indents[-1] if list_indents else 0
                if at_block_start and line.indent - container >= 4:
                    index = self._copy_run(lines, index, output)
                    continue
                if content_indent is not None:
                    list_indents.append(content_indent)
            at_block_start = False
            if line.starts_markup or self._run_has_table(lines, index):
                index = self._copy_run(lines, index, output)
                continue
            index += 1
            while index < len(lines) and line.joins(lines[index]):
                line = line.joined(lines[index])
                index += 1
            output.append(line)
        return "\n".join(line.text for line in output)

    @property
    def is_unwrapped(self) -> bool:
        return self.unwrapped == self.text

    def write_unwrapped(self) -> None:
        self.path.write_text(self.unwrapped, encoding="utf-8")

    @staticmethod
    def _front_matter_end(lines: list[Line], output: list[Line]) -> int:
        if not lines or lines[0].text != "---":
            return 0
        for index in range(1, len(lines)):
            if lines[index].text == "---":
                output.extend(lines[: index + 1])
                return index + 1
        return 0

    @staticmethod
    def _copy_fence(lines: list[Line], index: int, output: list[Line]) -> int:
        fence = lines[index].fence or ""
        output.append(lines[index])
        index += 1
        while index < len(lines):
            line = lines[index]
            output.append(line)
            index += 1
            closing = line.content.strip()
            if closing.startswith(fence[0] * len(fence)) and not closing.strip(fence[0]):
                break
        return index

    @staticmethod
    def _copy_raw(lines: list[Line], index: int, output: list[Line]) -> int:
        opener = lines[index]
        tag = opener.opens_raw_html
        end = f"</{tag}>" if tag else "-->"
        output.append(opener)
        index += 1
        while index < len(lines):
            line = lines[index]
            output.append(line)
            index += 1
            if end in line.text.lower():
                break
        return index

    @staticmethod
    def _copy_run(lines: list[Line], index: int, output: list[Line]) -> int:
        start = index
        while index < len(lines) and not lines[index].is_blank:
            if index > start and lines[index].fence is not None:
                break
            output.append(lines[index])
            index += 1
        return index

    @staticmethod
    def _run_has_table(lines: list[Line], index: int) -> bool:
        while index < len(lines) and not lines[index].is_blank:
            if TABLE_DELIMITER.match(lines[index].content):
                return True
            index += 1
        return False


# MARK: - Repository


def tracked_markdown(root: Path) -> list[Path]:
    result = subprocess.run(
        ["git", "-C", str(root), "ls-files", "-z", "--", *MARKDOWN_PATTERNS],
        check=True,
        capture_output=True,
        text=True,
    )
    return [root / name for name in result.stdout.split("\0") if name]


def main(arguments: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--fix", action="store_true", help="join wrapped lines in place")
    parser.add_argument("paths", nargs="*", type=Path, help="files to check (default: every tracked Markdown file)")
    options = parser.parse_args(arguments)

    paths = options.paths or tracked_markdown(REPOSITORY_ROOT)
    wrapped = [document for document in map(Document.read, paths) if not document.is_unwrapped]
    if options.fix:
        for document in wrapped:
            document.write_unwrapped()
        return 0
    for document in wrapped:
        name = os.path.relpath(document.path, REPOSITORY_ROOT)
        print(f"{name}: hard-wrapped paragraph; run Scripts/check-markdown-wrap.py --fix", file=sys.stderr)
    return 1 if wrapped else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
