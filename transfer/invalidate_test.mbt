///|
test "a failed checksum reopens only its block" {
  let done = @transfer.ResumePlan::new(12).record(@spans.Span::new(0, 12))
  let damaged = @spans.Span::new(3, 8)
  let retry = done.invalidate(damaged)
  assert_true(done.is_complete())
  assert_false(retry.is_complete())
  assert_eq(retry.received_bytes(), 7L)
  assert_eq(retry.next_requests(max_chunk=10, max_requests=1), [damaged])
  assert_true(retry.record(damaged).is_complete())
  let outside = @spans.Span::new(9, 13)
  let invalid : Result[@transfer.ResumePlan, @transfer.TransferError] = Ok(
    retry.invalidate(outside),
  ) catch {
    e => Err(e)
  }
  assert_true(invalid is Err(OutsideObject(_)))
}
