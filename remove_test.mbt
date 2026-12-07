///|
test "invalidate an interior page or a window crossing two extents" {
  let a = @spanledger.Span::new(1, 6)
  let b = @spanledger.Span::new(9, 12)
  let saved = @spanledger.SpanSet::empty().add(a).add(b)
  let split = saved.remove(@spanledger.Span::new(2, 4))
  assert_eq(split.iter().to_array(), [
    @spanledger.Span::new(1, 2),
    @spanledger.Span::new(4, 6),
    b,
  ])
  assert_eq(saved.remove(@spanledger.Span::new(5, 11)).iter().to_array(), [
    @spanledger.Span::new(1, 5),
    @spanledger.Span::new(11, 12),
  ])
  assert_eq(saved.remove(@spanledger.Span::new(6, 9)).covered_length(), 8L)
  assert_eq(saved.remove(@spanledger.Span::new(0, 15)).covered_length(), 0L)
}
