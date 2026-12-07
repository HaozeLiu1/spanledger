///|
test "bridging and duplicate arrivals coalesce without mutating prior snapshots" {
  let first = @spanledger.Span::new(0L, 3L)
  let last = @spanledger.Span::new(5L, 9L)
  let original = @spanledger.SpanSet::empty().add(last).add(first)
  let result = original.add(@spanledger.Span::new(3L, 5L)).add(last)
  assert_eq(original.iter().to_array(), [first, last])
  assert_eq(result.iter().to_array(), [@spanledger.Span::new(0L, 9L)])
  assert_eq(result.covered_length(), 9L)
}
