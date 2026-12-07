///|
/// Forget covered units in a window, retaining the two outside fragments
/// when a faulty page sits in the middle of a previously confirmed run.
pub fn SpanSet::remove(self : SpanSet, window : Span) -> SpanSet {
  let parts = []
  for part in self.parts {
    if window.end <= part.start || part.end <= window.start {
      parts.push(part)
    } else {
      if part.start < window.start {
        parts.push({ start: part.start, end: window.start, })
      }
      if window.end < part.end {
        parts.push({ start: window.end, end: part.end, })
      }
    }
  }
  { parts, }
}
