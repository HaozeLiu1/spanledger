///|
/// Sorted, disjoint spans. Adjacent spans always coalesce.
/// Published sets are immutable; editing a set returns a new value.
#derive(Eq)
pub struct SpanSet {
  priv parts : Array[Span]
}

///|
pub fn SpanSet::empty() -> SpanSet {
  { parts: [], }
}

///|
/// Iterate in increasing order. The backing array stays private.
pub fn SpanSet::iter(self : SpanSet) -> Iter[Span] {
  self.parts.iter()
}

///|
/// Merge one interval in a single pass, including touching boundaries.
pub fn SpanSet::add(self : SpanSet, span : Span) -> SpanSet {
  let parts = []
  let mut start = span.start
  let mut end = span.end
  let mut i = 0
  while i < self.parts.length() && self.parts[i].end < start {
    parts.push(self.parts[i])
    i += 1
  }
  while i < self.parts.length() && self.parts[i].start <= end {
    let current = self.parts[i]
    if current.start < start {
      start = current.start
    }
    if current.end > end {
      end = current.end
    }
    i += 1
  }
  parts.push({ start, end, })
  while i < self.parts.length() {
    parts.push(self.parts[i])
    i += 1
  }
  { parts, }
}

///|
/// Total covered units; disjoint nonnegative bounds keep the sum within Int64.
pub fn SpanSet::covered_length(self : SpanSet) -> Int64 {
  self.parts.iter().fold(init=0L, (total, part) => total + part.length())
}
