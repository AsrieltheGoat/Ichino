import 'dart:convert';
import 'dart:io';

/// Flutter 在打包资源时运行，应用只需读取生成的六位提交号。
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
        // 切换分支和在当前分支上提交时，都需要重新打包此资源。
        if (lines case [_, final head, final commonDir, final ref]) {
          inputs.addAll([head, '$commonDir/$ref', '$commonDir/packed-refs']);
        }
      }
    } on ProcessException {
      // 构建机没有 Git 时使用 CI 提供的提交号或资源默认值。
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
