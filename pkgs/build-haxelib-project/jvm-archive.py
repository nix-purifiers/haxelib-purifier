# SPDX-License-Identifier: MIT
"""Publish compiler-produced JVM bytecode with deterministic ZIP timestamps."""

from pathlib import Path, PurePosixPath
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipFile, ZipInfo


def publish(native_jar, output, group, artifact, version):
    directory = output / "repository" / group / artifact / version
    (directory / "jars").mkdir(parents=True)
    (directory / "ivys").mkdir()
    with ZipFile(native_jar) as native, ZipFile(directory / "jars" / f"{artifact}.jar", "w") as jar:
        names = set()
        for entry in native.infolist():
            name = entry.filename
            parts = name.removesuffix("/").split("/")
            if (
                name in names
                or PurePosixPath(name).is_absolute()
                or "\\" in name
                or any(part in ("", ".", "..") for part in parts)
            ):
                raise ValueError(f"Invalid or duplicate compiler JAR entry {name!r}")
            names.add(name)
            stable = ZipInfo(name)
            stable.external_attr = entry.external_attr
            jar.writestr(stable, native.read(entry))
        if not any(name.endswith(".class") for name in names):
            raise ValueError("Haxe JVM compiler produced no classes")

    project = ET.Element("ivy-module", version="2.0")
    ET.SubElement(project, "info", organisation=group, module=artifact, revision=version)
    ET.SubElement(
        ET.SubElement(project, "configurations"), "conf", name="default", visibility="public"
    )
    ET.SubElement(
        ET.SubElement(project, "publications"), "artifact",
        name=artifact, type="jar", ext="jar", conf="default"
    )
    ET.ElementTree(project).write(
        directory / "ivys" / "ivy.xml", encoding="utf-8", xml_declaration=True
    )


if __name__ == "__main__":
    source, destination, group_id, artifact_id, release = sys.argv[1:]
    publish(Path(source), Path(destination), group_id, artifact_id, release)
