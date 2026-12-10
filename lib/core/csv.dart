/// Quotes a CSV field when it contains a comma, a quote or a line break
/// (RFC 4180): `say "hi"` becomes `"say ""hi"""`.
String csvEscape(String value) {
  final needsQuotes = value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) return value;
  return '"${value.replaceAll('"', '""')}"';
}

/// Free text that starts with = + - @ (or a tab / carriage return) could be
/// run as a formula when the file is opened in Excel or Sheets. A note typed
/// by either spouse should never do that, so such text gets a leading
/// apostrophe (the standard mitigation; it shows as a visible apostrophe in
/// the CSV). Use it for text fields only, never for numbers.
String csvSafeText(String value) {
  if (value.isEmpty) return value;
  const risky = ['=', '+', '-', '@', '\t', '\r'];
  return risky.contains(value[0]) ? "'$value" : value;
}

/// Rows of already-prepared strings to CSV text, one `\r\n` per row.
String toCsv(List<List<String>> rows) {
  final lines = rows.map((r) => r.map(csvEscape).join(','));
  return '${lines.join('\r\n')}\r\n';
}
