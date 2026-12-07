#!/usr/bin/env python3
"""Run the production logger in isolated temporary directories on macOS."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix="starry-logging-") as directory:
    work = Path(directory)
    source = (root / "WallpaperExtension/Logging.swift").read_text()
    original = 'FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")'
    assert source.count(original) == 1
    source = source.replace(original, 'URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)')
    (work / "main.swift").write_text(source + '\n' + (root / "Tests/LoggingTests.swift").read_text())
    subprocess.run(["xcrun", "swiftc", "-swift-version", "6", str(work / "main.swift"), "-o", str(work / "verify")], check=True)
    for scenario in ["rotation", "concurrent", "open-failure", "write-failure"]:
        target = work / scenario
        target.mkdir()
        subprocess.run([str(work / "verify"), str(target), scenario], check=True)
