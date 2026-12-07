///|
test "half-open spans include the first offset and exclude the end" {
  let s = @spanledger.Span::new(0L, 8L)
  assert_eq(s.length(), 8L)
  assert_true(s.contains(0L))
  assert_false(s.contains(8L))
}

///|
test "reject invalid and empty bounds" {
  for pair in [(-1L, 2L), (2L, 2L), (5L, 2L)] {
    let result = Some(@spanledger.Span::new(pair.0, pair.1)) catch { _ => None }
    guard result is None else { fail("invalid interval accepted") }
  }
}
