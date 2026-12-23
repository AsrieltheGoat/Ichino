import 'dart:convert';
import 'dart:io';

/// Flutter runs this when bundling assets. The app reads the generated six-character commit ID.
void main(List<String> arguments) {
  String pathFor(String flag) => arguments
      .singleWhere((arg) => arg.startsWith(flag))
      .substring(flag.length);

  final output = File(pathFor('--output='));
  final inputs = <String>{'bin/build_commit.dart'};
  var commit = Platform.environment['GITHUB_SHA'] ?? '';
  if (FileSystemEntity.typeSync('.git') != FileSystemEntityType.notFound) {
    try {
      final git = Process.runSync('git', [
        'rev-parse',
        'HEAD',
        '--git-path',
        'HEAD',
        '--git-common-dir',
        '--symbolic-full-name',
        'HEAD',
      ]);
      final lines = const LineSplitter().convert(git.stdout as String);
      if (git.exitCode == 0 && lines.isNotEmpty) {
        commit = lines.first;
        // Rebuild this asset when switching branches or committing on the current branch.
        if (lines case [_, final head, final commonDir, final ref]) {
          inputs.addAll([head, '$commonDir/$ref', '$commonDir/packed-refs']);
        }
      }
    } on ProcessException {
      // If Git is unavailable, use the CI commit ID or the default asset value.
    }
  }

  final short = RegExp(r'^[0-9a-fA-F]{6,}$').hasMatch(commit)
      ? commit.substring(0, 6).toLowerCase()
      : File(pathFor('--input=')).readAsStringSync().trim();
  output.writeAsStringSync(short);

  final dependencies = inputs
      .where((path) => File(path).existsSync())
      .map((path) => path.replaceAll(r'\', '/').replaceAll(' ', r'\ '))
      .join(' ');
  File('${output.path}.d').writeAsStringSync('commit.txt: $dependencies');
}
