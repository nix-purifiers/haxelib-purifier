{ pkgs }:
let
  build = pkgs.haxelib-purifier.buildHaxeProject {
    src = ./fixtures/jvm;
    buildCommand = "";
    jvmTargets.api = {
      types = [ "sample.Answers" ];
      groupId = "sample";
      artifactId = "haxe-answers";
      version = "1.0";
    };
  };
  artifact = build.packages.jvm-api;
in
pkgs.runCommand "haxe-native-jvm-consumer" { nativeBuildInputs = [ pkgs.jdk21 ]; } ''
  original="${artifact}/repository/sample/haxe-answers/1.0/jars/haxe-answers.jar"
  cat > Consumer.java <<'JAVA'
  class Consumer {
    public static void main(String[] args) {
      if (sample.Answers.answer() != 42) throw new AssertionError();
    }
  }
  JAVA
  for repository in "${artifact.projections.maven}" "${artifact.projections.ivy}"; do
    jar=$(find "$repository" -name '*.jar')
    test -f "$jar"
    cmp "$original" "$jar"
    javac -cp "$jar" Consumer.java
    java -cp "$jar:." Consumer
  done
  touch "$out"
''
