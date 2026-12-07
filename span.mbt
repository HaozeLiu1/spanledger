///|
/// A rejected pair of endpoints, preserved for diagnostics.
#derive(Eq, Debug)
pub(all) suberror BoundsError {
  InvalidBounds(Int64, Int64)
}

///|
/// A non-empty interval covering start and excluding end.
#derive(Eq, Debug)
pub struct Span {
  start : Int64
  end : Int64
}

///|
/// Both endpoints must be nonnegative and start must be strictly below end.
pub fn Span::new(start : Int64, end : Int64) -> Span raise BoundsError {
  if start < 0L || start >= end {
    raise InvalidBounds(start, end)
  }
  { start, end, }
}

///|
pub fn Span::length(self : Span) -> Int64 {
  self.end - self.start
}

///|
pub fn Span::contains(self : Span, offset : Int64) -> Bool {
  self.start <= offset && offset < self.end
}
