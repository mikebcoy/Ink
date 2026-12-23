import 'dart:math';

String createStableId(String prefix) {
  final random = Random.secure();
  final entropy = List<int>.generate(16, (_) => random.nextInt(256));
  final suffix = entropy
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$suffix';
}
