/// Whole calendar days from [from] to [to] (negative when [to] is earlier).
/// Computed on UTC dates so daylight-saving changes cannot shift the result.
int daysBetween(DateTime from, DateTime to) {
  return DateTime.utc(to.year, to.month, to.day)
      .difference(DateTime.utc(from.year, from.month, from.day))
      .inDays;
}
