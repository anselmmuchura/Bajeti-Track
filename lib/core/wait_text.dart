/// "30 seconds", "1 minute", "5 minutes" - rounded up so the person never
/// tries a moment too early.
String waitText(Duration d) {
  final seconds = (d.inMilliseconds / 1000).ceil();
  if (seconds < 60) return seconds == 1 ? '1 second' : '$seconds seconds';
  final minutes = (seconds / 60).ceil();
  return minutes == 1 ? '1 minute' : '$minutes minutes';
}
