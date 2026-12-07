import 'dart:convert';

/// Reads completed SSE frames even when a response splits a line across bytes.
Stream<String> parseEventFrames(
  Stream<List<int>> input,
  Set<String> names,
) async* {
  var eventName = '';
  await for (final line
      in input.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (names.contains(eventName)) yield eventName;
      eventName = '';
    } else if (line.startsWith('event:')) {
      eventName = line.substring(6).trim();
    }
  }
}
