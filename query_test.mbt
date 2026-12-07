///|
test "gaps and membership use exclusive ends and clip at query boundaries" {
  let left = @spanledger.Span::new(4, 6)
  let right = @spanledger.Span::new(9, 14)
  let set = @spanledger.SpanSet::empty().add(left).add(right)
  assert_true(set.contains(4))
  assert_false(set.contains(6))
  assert_false(set.contains(-1))
  assert_eq(set.gaps(@spanledger.Span::new(5, 12)), [
    @spanledger.Span::new(6, 9),
  ])
  assert_eq(set.gaps(left), [])
  assert_eq(set.gaps(@spanledger.Span::new(0, 4)), [@spanledger.Span::new(0, 4)])
}
