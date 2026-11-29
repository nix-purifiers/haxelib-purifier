# SPDX-License-Identifier: MIT
{
  lib,
  runCommand,
  python3,
  purifier,
  lock,
  coordinate,
  relative,
  producer,
  targets,
  reservedNames,
}:
let
  captured = map (node: node.name) lock.data.nodes;
  librariesFor =
    target: target.libraries or (lib.optional lock.data.project.package lock.data.project.name);
  validType =
    value:
    builtins.isString value
    && builtins.match "[A-Za-z_][A-Za-z0-9_]*(\\.[A-Za-z_][A-Za-z0-9_]*)*" value != null;
  valid =
    name: target:
    coordinate name
    && !(builtins.elem name reservedNames)
    && builtins.isAttrs target
    && builtins.all (
      key:
      builtins.elem key [
        "types"
        "classPaths"
        "libraries"
        "groupId"
        "artifactId"
        "version"
      ]
    ) (builtins.attrNames target)
    && builtins.isList (target.types or null)
    && target.types != [ ]
    && builtins.all validType target.types
    && target.types == lib.unique target.types
    && builtins.isList (target.classPaths or [ ])
    && builtins.all (path: path == "." || relative path) (target.classPaths or [ ])
    && builtins.isList (librariesFor target)
    && builtins.all (library: library == lock.data.project.name || builtins.elem library captured) (
      librariesFor target
    )
    && coordinate (target.groupId or null)
    && builtins.all coordinate (lib.splitString "." target.groupId)
    && coordinate (target.artifactId or null)
    && coordinate (target.version or null);
in
assert lib.assertMsg
  (
    builtins.isAttrs targets
    && (targets == { } || builtins.elem "hxjava" captured)
    && builtins.all (name: valid name targets.${name}) (builtins.attrNames targets)
  )
  "haxelib-purifier: jvmTargets requires captured hxjava, distinct target names, qualified Haxe types, captured libraries and Maven coordinates";
lib.mapAttrs (
  name: target:
  let
    coordinates = lib.escapeShellArgs [
      target.groupId
      target.artifactId
      target.version
    ];
    args = lib.escapeShellArgs (
      lib.concatMap (path: [
        "-cp"
        path
      ]) (target.classPaths or [ ])
      ++ lib.concatMap (library: [
        "-lib"
        library
      ]) (librariesFor target)
      ++ target.types
    );
    artifact = runCommand "haxe-jvm-${name}" { nativeBuildInputs = [ python3 ]; } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME" source
      cp -pr ${producer}/source/. source/
      chmod -R u+w source
      cd source
      ${producer}/bin/haxe ${args} -lib hxjava --jvm "$TMPDIR/native.jar"
      python3 ${./jvm-archive.py} "$TMPDIR/native.jar" "$out" ${coordinates}
    '';
  in
  artifact
  // {
    projections = purifier.jvmProjections {
      producer = artifact;
      repository = "${artifact}/repository";
      formats = [
        "maven"
        "ivy"
      ];
      inherit runCommand python3;
      name = "haxe-jvm-${name}-projection";
    };
  }
) targets
