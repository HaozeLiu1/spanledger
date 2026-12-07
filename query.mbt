///|
/// First index whose span extends past offset (partition on exclusive ends).
fn SpanSet::first_after(self : SpanSet, offset : Int64) -> Int32 {
  let mut low = 0
  let mut high = self.parts.length()
  while low < high {
    let mid = low + (high - low) / 2
    if self.parts[mid].end <= offset {
      low = mid + 1
    } else {
      high = mid
    }
  }
  low
}

///|
pub fn SpanSet::contains(self : SpanSet, offset : Int64) -> Bool {
  let i = self.first_after(offset)
  i < self.parts.length() && self.parts[i].start <= offset
}

///|
/// Lazily emit uncovered spans within the requested window. Each iterator
/// owns its cursor; starting late in a large ledger takes a binary search.
pub fn SpanSet::iter_gaps(self : SpanSet, window : Span) -> Iter[Span] {
  let mut cursor = window.start
  let mut i = self.first_after(cursor)
  Iter(() => {
    while cursor < window.end {
      if i == self.parts.length() || self.parts[i].start >= window.end {
        let tail : Span = { start: cursor, end: window.end, }
        cursor = window.end
        return Some(tail)
      }
      let part = self.parts[i]
      i += 1
      let start = cursor
      cursor = part.end
      if start < part.start {
        return Some({ start, end: part.start, })
      }
    }
    None
  })
}

///|
pub fn SpanSet::gaps(self : SpanSet, window : Span) -> Array[Span] {
  self.iter_gaps(window).to_array()
}
