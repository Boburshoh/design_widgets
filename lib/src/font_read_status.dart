/// The first failed read of a face, shared by its instances and drawing operations.
final class FontReadStatus {
  /// What failed, or null while reads succeed.
  String? problem;

  /// Reads one operation, leaving further operations to the engine after a malformed table.
  T? read<T>(String operation, T Function() read) {
    if (problem != null) return null;
    try {
      return read();
    } on Object catch (error) {
      if (error is! FormatException && error is! ArgumentError && error is! StateError) rethrow;
      problem ??= '$operation: $error';
      return null;
    }
  }
}
