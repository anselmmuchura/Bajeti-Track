/// A Firestore write is saved on the phone immediately and sent when there is
/// a connection, but its Future only completes once the server answers, which
/// never happens while offline. Do not make the person wait for that: a
/// rejection that arrives quickly (for example permission-denied) still
/// surfaces, otherwise we carry on.
Future<void> settleWrite(Future<void> write) {
  return write.timeout(const Duration(seconds: 2), onTimeout: () {});
}
