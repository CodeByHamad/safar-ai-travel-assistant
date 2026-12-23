import 'dart:math' as math;

/// Runs a bounded number of IO operations while retaining input order.
Future<List<R>> mapConcurrent<T, R>(
  Iterable<T> input,
  Future<R> Function(T) action, {
  int concurrency = 4,
}) async {
  if (concurrency < 1) throw ArgumentError.value(concurrency, 'concurrency');
  final items = input.toList(growable: false);
  final results = List<R?>.filled(items.length, null);
  var next = 0;
  Future<void> worker() async {
    while (next < items.length) {
      final index = next++;
      results[index] = await action(items[index]);
    }
  }

  await Future.wait(
    List.generate(math.min(concurrency, items.length), (_) => worker()),
  );
  return results.cast<R>();
}
