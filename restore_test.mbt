///|
test "canonical snapshots validate order, gaps and ownership of the input" {
  let first = @spanledger.Span::new(1, 3)
  let next = @spanledger.Span::new(5, 8)
  let adjacent = @spanledger.Span::new(3, 5)
  let parts = [first, next]
  guard @spanledger.SpanSet::from_sorted(parts) is Some(set) else {
    fail("valid snapshot")
  }
  parts[0] = next
  assert_eq(set.iter().to_array(), [first, next])
  for invalid in [[next, first], [first, first], [first, adjacent]] {
    assert_true(@spanledger.SpanSet::from_sorted(invalid) is None)
  }
  assert_true(@spanledger.SpanSet::from_sorted([]) is Some(_))
}
