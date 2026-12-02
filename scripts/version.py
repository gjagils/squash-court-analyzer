#!/usr/bin/env python3
"""One place for the version and build numbers of the app (docs/versies.md).

This file is the same in every app; what differs per app is scripts/version.json.

Three layers, one term each:

    Productie   2.1 (3)      App Store and Google Play: a Test build that was approved
    Test        2.2 (2)      TestFlight and the Play test tracks: the 2nd upload of 2.2
    Lokaal      2.2 (2.1)    from the Mac onto your own phone: the 1st build after Test build 2

The version (2.2) is the same on iOS and Android. A new test round is a new
version; when Test is approved, that same build becomes Productie, so the
version on Test is the version Productie gets. The build starts at 1 again
with every version and only goes up with an upload to testers. What is
committed is the last upload (build 0 = nothing uploaded yet). A local build
keeps its own counter in the git-ignored file .internal-build and never reaches
a store or git.

    iOS      MARKETING_VERSION = 2.2      CURRENT_PROJECT_VERSION = 2  (2.1 local)
    Android  versionCode = 2·1.000.000 + 2·10.000 + 2·100 (+ local counter)

The Android versionCode must always go up and can never start over, hence the
formula: minor, build and the local counter stay below 100.

    scripts/version.py show                  # Productie, Test and Lokaal at a glance
    scripts/version.py check                 # all files agree (lint / CI)
    scripts/version.py set 2.2               # new test round: version 2.2, build 0
    scripts/version.py upload                # build + 1: right before an upload to Test
    scripts/version.py tag                   # git tag test/2.2-2 on the uploaded commit
    scripts/version.py tag --productie       # git tag productie/2.2-2: this build went live
    scripts/version.py tag --productie --version 2.1 --build 3 [--ref <commit>]
                                             # the same for a build from before the current numbers
    scripts/version.py internal --new        # count a local build: 2.2 (2.1)
    scripts/version.py internal --xcode      # for it: CURRENT_PROJECT_VERSION=2.1  (xcodebuild ... $(...))
    scripts/version.py internal --gradle     # for it: -PappInternal=1              (./gradlew ... $(...))
"""
import argparse
import json
import os
import re
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CONFIG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "version.json")
COUNTER = os.path.join(ROOT, ".internal-build")

# `MARKETING_VERSION = 2.2;` in a project.pbxproj, `MARKETING_VERSION: "2.2"` in an
# XcodeGen project.yml; a reference such as $(MARKETING_VERSION) is left alone
IOS_VALUE = r'({key})( = |: ")([\d.]+)(;|")'


def config() -> dict:
    """ios: the files that carry the iOS numbers; gradle: the Android build file
    (absent for an iOS-only app); prefix: the name of the Gradle values
    (appVersion, appBuild, appCode and the property -PappInternal)."""
    with open(CONFIG) as handle:
        loaded = json.load(handle)
    loaded.setdefault("gradle", None)
    loaded.setdefault("prefix", "app")
    return loaded


def path(relative: str) -> str:
    return os.path.join(ROOT, relative)


def android_code(version: str, build: int, internal: int = 0) -> int:
    # A third number (2.1.1, from before this scheme) does not count: the
    # next version is a new X.Y and so still higher
    major, minor = (int(part) for part in version.split(".")[:2])
    if not (0 <= minor < 100 and 0 <= build < 100 and 0 <= internal < 100):
        raise ValueError("minor, build and internal must be below 100")
    return major * 1_000_000 + minor * 10_000 + build * 100 + internal


def build_text(build: int, internal: int = 0) -> str:
    return f"{build}.{internal}" if internal else str(build)


def label(version: str, build: int, internal: int = 0) -> str:
    """How every layer is written: 2.2 (2), local 2.2 (2.1)."""
    return f"{version} ({build_text(build, internal)})"


def android_name(version: str, build: int, internal: int = 0) -> str:
    return label(version, build, internal)


def valid_version(version: str) -> str:
    if not re.fullmatch(r"\d+\.\d+", version):
        sys.exit(f"Versie '{version}' moet de vorm 2.2 hebben")
    return version


# MARK: reading and writing the project files

def read_ios() -> tuple:
    versions, builds = set(), set()
    for relative in config()["ios"]:
        with open(path(relative)) as handle:
            text = handle.read()
        versions |= {found[2] for found in re.findall(IOS_VALUE.format(key="MARKETING_VERSION"), text)}
        builds |= {found[2] for found in re.findall(IOS_VALUE.format(key="CURRENT_PROJECT_VERSION"), text)}
    if len(versions) != 1 or len(builds) != 1:
        sys.exit(f"De iOS-bestanden hebben verschillende waarden: versie {sorted(versions)}, build {sorted(builds)}")
    build = builds.pop()
    if not build.isdigit():
        sys.exit(f"Build {build} is een lokale build: in git hoort de laatste upload te staan")
    return versions.pop(), int(build)


def read_android():
    """Version, build and versionCode from the Gradle file; None for an iOS-only app."""
    settings = config()
    if not settings["gradle"]:
        return None
    prefix = settings["prefix"]
    with open(path(settings["gradle"])) as handle:
        text = handle.read()
    version = re.search(rf'val {prefix}Version = "([\d.]+)"', text)
    build = re.search(rf"val {prefix}Build = (\d+)", text)
    code = re.search(rf"val {prefix}Code = (\d+)", text)
    if not (version and build and code):
        sys.exit(f"{settings['gradle']} mist {prefix}Version, {prefix}Build of {prefix}Code")
    return version.group(1), int(build.group(1)), int(code.group(1))


def write(version: str, build: int) -> None:
    settings = config()
    for relative in settings["ios"]:
        with open(path(relative)) as handle:
            text = handle.read()
        text = re.sub(IOS_VALUE.format(key="MARKETING_VERSION"), rf"\g<1>\g<2>{version}\g<4>", text)
        text = re.sub(IOS_VALUE.format(key="CURRENT_PROJECT_VERSION"), rf"\g<1>\g<2>{build}\g<4>", text)
        with open(path(relative), "w") as handle:
            handle.write(text)
    if settings["gradle"]:
        prefix = settings["prefix"]
        with open(path(settings["gradle"])) as handle:
            text = handle.read()
        text = re.sub(rf'val {prefix}Version = "[\d.]+"', f'val {prefix}Version = "{version}"', text)
        text = re.sub(rf"val {prefix}Build = \d+", f"val {prefix}Build = {build}", text)
        text = re.sub(rf"val {prefix}Code = \d+", f"val {prefix}Code = {android_code(version, build)}", text)
        with open(path(settings["gradle"]), "w") as handle:
            handle.write(text)
    if os.path.exists(COUNTER):
        os.remove(COUNTER)


def problems() -> list:
    version, build = read_ios()
    android = read_android()
    if android is None:
        return []
    android_version, android_build, code = android
    found = []
    if version != android_version:
        found.append(f"versie: iOS {version}, Android {android_version}")
    if build != android_build:
        found.append(f"build: iOS {build}, Android {android_build}")
    if code != android_code(android_version, android_build):
        found.append(f"versionCode {code} hoort {android_code(android_version, android_build)} te zijn")
    return found


# MARK: the local counter (never in git)

def current_internal(version: str, build: int) -> int:
    """The local build number after upload `build` of `version` (0 = none yet)."""
    if os.path.exists(COUNTER):
        with open(COUNTER) as handle:
            saved = json.load(handle)
        if saved.get("version") == version and saved.get("build") == build:
            return saved.get("n", 0)
    return 0


def new_internal(version: str, build: int) -> int:
    n = current_internal(version, build) + 1
    with open(COUNTER, "w") as handle:
        json.dump({"version": version, "build": build, "n": n}, handle)
    return n


# MARK: git tags: which commit is on Test, which one is in Productie

def tag_name(layer: str, version: str, build: int) -> str:
    return f"{layer}/{version}-{build}"


def parse_tag(name: str):
    """('productie', '2.1', 3) for productie/2.1-3; None for any other tag."""
    found = re.fullmatch(r"(test|productie)/(\d+(?:\.\d+)+)-(\d+)", name)
    return (found.group(1), found.group(2), int(found.group(3))) if found else None


def newest(names: list, layer: str):
    """The highest version and build among the tags of one layer; None without one."""
    parsed = [tag for tag in map(parse_tag, names) if tag and tag[0] == layer]
    if not parsed:
        return None
    best = max(parsed, key=lambda tag: ([int(part) for part in tag[1].split(".")], tag[2]))
    return best[1], best[2]


def git(*arguments: str) -> str:
    done = subprocess.run(["git", "-C", ROOT, *arguments], capture_output=True, text=True)
    if done.returncode != 0:
        sys.exit(done.stderr.strip() or f"git {' '.join(arguments)} mislukte")
    return done.stdout.strip()


def tags() -> list:
    return git("tag", "--list").split()


def tag_plan(productie: bool, wanted, ref, existing: list, current: tuple) -> tuple:
    """The tag to make and the commit it points at. `wanted` is (version, build), or
    None for the numbers in the project; an earlier build needs to know its commit."""
    version, build = wanted or current
    if build == 0:
        sys.exit(f"{version} build 0 is nog niet geüpload: er valt niets te taggen")
    test = tag_name("test", version, build)
    if not productie:
        if not ref and (version, build) != current:
            sys.exit(f"{label(version, build)} is niet de build in het project: geef de commit mee met --ref")
        return test, ref or "HEAD"
    # Productie is the commit that was uploaded to Test, not whatever came after
    name = tag_name("productie", version, build)
    if ref:
        return name, ref
    if test in existing:
        return name, test
    if (version, build) != current:
        sys.exit(f"Er is geen tag {test}: geef de commit van {label(version, build)} mee met --ref")
    return name, "HEAD"


def make_tag(productie: bool, wanted=None, ref=None) -> str:
    name, target = tag_plan(productie, wanted, ref, tags(), read_ios())
    git("tag", name, target)
    return name


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("show")
    sub.add_parser("check")
    set_cmd = sub.add_parser("set")
    set_cmd.add_argument("version")
    set_cmd.add_argument("--build", type=int, default=0)
    sub.add_parser("upload")
    tag = sub.add_parser("tag")
    tag.add_argument("--productie", action="store_true", help="this build went live: tag productie/2.2-2")
    tag.add_argument("--version", help="an earlier version than the one in the project, e.g. 2.1")
    tag.add_argument("--build", type=int, help="its build, e.g. 3")
    tag.add_argument("--ref", help="the commit that was uploaded (default: the test tag, else HEAD)")
    internal = sub.add_parser("internal")
    internal.add_argument("--new", action="store_true", help="count a new local build (build 2 -> 2.1 -> 2.2)")
    internal.add_argument("--xcode", action="store_true", help="print the xcodebuild setting for the current local number")
    internal.add_argument("--gradle", action="store_true", help="print the Gradle property for the current local number")
    args = parser.parse_args()

    if args.command == "show":
        version, build = read_ios()
        live = newest(tags(), "productie")
        n = current_internal(version, build)
        print("Productie ", label(*live) if live else "nog geen tag (scripts/version.py tag --productie)")
        print("Test      ", label(version, build) if build else f"{version}: nog niets geüpload")
        print("Lokaal    ", label(version, build, n) if n else "nog geen lokale build na deze upload")
        if read_android():
            print(f"  Android versionCode {android_code(version, build)}")
        for line in problems():
            print("  LET OP:", line)
    elif args.command == "check":
        found = problems()
        for line in found:
            print("Versie-afwijking:", line)
        sys.exit(1 if found else 0)
    elif args.command == "set":
        write(valid_version(args.version), args.build)
        print(f"{args.version} build {args.build}")
    elif args.command == "upload":
        version, build = read_ios()
        write(version, build + 1)
        print(f"{label(version, build + 1)}: klaar voor een upload naar Test")
    elif args.command == "tag":
        if (args.version is None) != (args.build is None):
            sys.exit("Geef --version en --build samen")
        wanted = (args.version, args.build) if args.version else None
        print(make_tag(args.productie, wanted, args.ref))
    elif args.command == "internal":
        version, build = read_ios()
        n = new_internal(version, build) if args.new else current_internal(version, build)
        if args.xcode:
            print(f"CURRENT_PROJECT_VERSION={build_text(build, n)}")
        elif args.gradle:
            print(f"-P{config()['prefix']}Internal={n}")
        else:
            print(label(version, build, n))


if __name__ == "__main__":
    main()
