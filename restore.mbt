///|
/// Rebuild a set from a canonical snapshot in O(n). Adjacent, overlapping
/// or out-of-order spans cannot occur in a canonical encoding.
pub fn SpanSet::from_sorted(spans : Array[Span]) -> SpanSet? {
  for i = 1; i < spans.length(); i = i + 1 {
    if spans[i - 1].end >= spans[i].start {
      return None
    }
  }
  Some({ parts: spans.copy(), })
}
