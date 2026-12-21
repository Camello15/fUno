String two(int value) => value.toString().padLeft(2, '0');

/// 71234 → "1:11.234"
String formatLap(int ms) {
  final minutes = ms ~/ 60000;
  final seconds = two(ms ~/ 1000 % 60);
  final millis = (ms % 1000).toString().padLeft(3, '0');
  return '$minutes:$seconds.$millis';
}

String formatDate(DateTime date) {
  final d = date.toLocal();
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}
