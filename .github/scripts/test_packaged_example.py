"""Run the README quick start using only files shipped in the release archive."""

import argparse
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile


def verify(archive: Path) -> None:
    with TemporaryDirectory(prefix="spanledger-consumer-") as temp:
        workspace = Path(temp)
        library = workspace / "library"
        consumer = workspace / "consumer"
        with ZipFile(archive) as package:
            package.extractall(library)
        readme = (library / "README.md").read_text(encoding="utf-8")
        manifest = (library / "moon.mod").read_text(encoding="utf-8")
        metadata = dict(re.findall(r'^(name|version) = "([^"]+)"$', manifest, re.M))
        dependency = f'import {{ "{metadata["name"]}@{metadata["version"]}" }}'
        if f"`{dependency}`" not in readme:
            raise ValueError("The README dependency does not match the packaged module.")

        snippets = re.findall(r"^```moonbit\n(.*?)^```$", readme, re.M | re.S)
        [imports] = [snippet for snippet in snippets if snippet.startswith("import {")]
        [test] = [snippet for snippet in snippets if snippet.startswith("test ")]
        consumer.mkdir()
        (consumer / "moon.mod").write_text(
            f'name = "example/downstream"\n{dependency}\n', encoding="utf-8"
        )
        (consumer / "moon.pkg").write_text(imports, encoding="utf-8")
        (consumer / "resume_test.mbt").write_text(test, encoding="utf-8")
        subprocess.run(
            ["moon", "work", "init", "consumer", "library"], cwd=workspace, check=True
        )
        for target in ("wasm", "js"):
            subprocess.run(
                ["moon", "test", "consumer", "--target", target], cwd=workspace, check=True
            )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    verify(parser.parse_args().archive)
