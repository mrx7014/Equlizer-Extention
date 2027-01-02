#!/usr/bin/env python3
"""Prepare version bump, CHANGELOG entry and release notes for Equalizer for YouTube."""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys
from pathlib import Path

SEMVER = re.compile(r"^\d+\.\d+\.\d+$")


def git(*args):
    try:
        return subprocess.check_output(["git", *args], text=True, stderr=subprocess.DEVNULL).strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        return ""


def normalize_version(raw):
    clean = (raw or "").strip().lstrip("vV")
    return clean


def bump_changelog(changelog, version, items, date):
    text = changelog.read_text(encoding="utf-8") if changelog.exists() else "# Changelog\n"
    if f"## [{version}]" in text:
        return text
    bullets = "\n".join(f"- {item}" for item in items) or "- See the commit history for details."
    section = f"\n## [{version}] - {date}\n\n{bullets}\n"
    marker = "# Changelog\n"
    if text.startswith(marker):
        text = marker + section + text[len(marker):]
    else:
        text = "# Changelog\n" + section + text
    return text


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", default="")
    parser.add_argument("--release-notes", default="")
    parser.add_argument("--release-type", default="stable")
    parser.add_argument("--notes-out", default="release-notes.md")
    parser.add_argument("--github-output", default="")
    parser.add_argument("--update-files", action="store_true")
    args = parser.parse_args()

    ref = os.environ.get("GITHUB_REF", "")
    ref_name = os.environ.get("GITHUB_REF_NAME", "")
    repo = os.environ.get("GITHUB_REPOSITORY", "mrx7014/Equlizer-Extention")
    manifest_path = Path("manifest.json")
    changelog_path = Path("CHANGELOG.md")

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    current = manifest.get("version", "1.0.0")

    if ref.startswith("refs/tags/v"):
        clean = normalize_version(ref_name) or current
    else:
        clean = normalize_version(args.version) or current
    if not SEMVER.match(clean):
        sys.exit(f"Invalid semantic version: {clean!r} (expected X.Y.Z)")
    tag = f"v{clean}"

    extra = [line.strip("- ").strip() for line in args.release_notes.splitlines() if line.strip()]
    noise = ("chore(release):", "Delete apply_equalizer_improvements.sh", "Merge branch")

    def clean_items(lines):
        seen, result = set(), []
        for line in lines:
            item = line.strip().lstrip("- ").strip()
            if not item or line.lstrip().startswith("#") or line.strip() == "---" \
               or any(n in item for n in noise) or item in seen:
                continue
            seen.add(item)
            result.append(f"- {item}")
        return result

    def changelog_items():
        if not changelog_path.exists():
            return []
        text = changelog_path.read_text(encoding="utf-8")
        m = re.search(rf"^## \[{re.escape(clean)}\][^\n]*\n(.*?)(?=^## \[|\Z)", text, re.M | re.S)
        return clean_items(m.group(1).splitlines()) if m else []

    prev_tag = git("describe", "--tags", "--abbrev=0", f"{tag}^")
    commits = git("log", "--pretty=format:- %s", f"{prev_tag}..HEAD") if prev_tag else git("log", "-10", "--pretty=format:- %s")
    curated = changelog_items()
    items = clean_items(extra) + (curated or clean_items(commits.splitlines()))

    date = datetime.date.today().isoformat()
    if args.update_files:
        if clean != current:
            manifest["version"] = clean
            manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        changelog_path.write_text(bump_changelog(changelog_path, clean, items, date), encoding="utf-8")

    # Absolute tag URL so the banner renders in the GitHub Release body.
    banner = f"https://raw.githubusercontent.com/{repo}/{tag}/assets/banner.svg"
    zip_name = f"Equalizer-for-YouTube-{tag}.zip"
    notes = [
        f"![Equalizer for YouTube]({banner})",
        "",
        f"# Equalizer for YouTube {tag}",
        "",
        "Real-time echo, reverb and bass controls for YouTube — Manifest V3, no analytics.",
        "",
        "## What's new",
        "",
        *(items or ["- Maintenance update."]),
        "",
        "## Install",
        "",
        "1. Download and extract the ZIP asset below.",
        "2. Open `chrome://extensions`, enable **Developer mode**.",
        "3. Click **Load unpacked** and select the extracted folder.",
        "",
        "Verify the download with the included `checksums.txt` (`sha256sum -c checksums.txt`).",
        "",
        f"**Full changelog:** https://github.com/{repo}/commits/{tag}",
        "",
    ]
    Path(args.notes_out).write_text("\n".join(notes), encoding="utf-8")

    if args.github_output:
        with open(args.github_output, "a", encoding="utf-8") as out:
            out.write(f"tag={tag}\nversion={clean}\nrelease_type={args.release_type}\nzip={zip_name}\n")

    print(f"Version: {clean} | Tag: {tag} | Type: {args.release_type}")
    print(f"Notes written to {args.notes_out}")


if __name__ == "__main__":
    main()
