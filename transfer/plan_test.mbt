///|
test "duplicate and reordered receipts survive checkpoint replay" {
  let empty = @transfer.ResumePlan::new(12)
  let partial = empty
    .record(@spans.Span::new(7, 10))
    .record(@spans.Span::new(2, 5))
    .record(@spans.Span::new(4, 8))
    .record(@spans.Span::new(2, 5))
  assert_eq(empty.received_bytes(), 0L)
  assert_eq(partial.received_bytes(), 8L)
  assert_false(partial.is_complete())
  let mut restored = @transfer.ResumePlan::new(partial.total_bytes)
  for part in partial.confirmed() {
    restored = restored.record(part)
  }
  let missing = restored.next_requests(max_chunk=4, max_requests=4)
  assert_eq(missing.length(), 2)
  assert_true(missing[0] == @spans.Span::new(0, 2))
  assert_true(missing[1] == @spans.Span::new(10, 12))
  let done = restored.record(missing[1]).record(missing[0])
  assert_true(done.is_complete())
  assert_eq(done.next_requests(max_chunk=1, max_requests=1).length(), 0)
}

///|
test "budget stops mid-gap and outstanding chunks repeat until acknowledged" {
  let plan = @transfer.ResumePlan::new(21).record(@spans.Span::new(3, 6))
  let first = plan.next_requests(max_chunk=4, max_requests=3)
  assert_eq(first.length(), 3)
  assert_true(first[0] == @spans.Span::new(0, 3))
  assert_true(first[1] == @spans.Span::new(6, 10))
  assert_true(first[2] == @spans.Span::new(10, 14))
  let repeated = plan.next_requests(max_chunk=4, max_requests=3)
  assert_true(repeated == first)
  let second = plan
    .record(first[0])
    .record(first[1])
    .record(first[2])
    .next_requests(max_chunk=4, max_requests=3)
  assert_eq(second.length(), 2)
  assert_true(second[0] == @spans.Span::new(14, 18))
  assert_true(second[1] == @spans.Span::new(18, 21))
}

///|
test "huge sparse objects need only the requested prefix of missing bytes" {
  let limit = 9223372036854775807L
  let empty = @transfer.ResumePlan::new(limit)
  let prefix = empty.next_requests(max_chunk=1, max_requests=2)
  assert_eq(prefix.length(), 2)
  assert_eq(prefix[1].end, 2L)
  let nearly_done = empty.record(@spans.Span::new(0, limit - 3))
  let tail = nearly_done.next_requests(max_chunk=limit, max_requests=5)
  assert_eq(tail.length(), 1)
  assert_true(tail[0] == @spans.Span::new(limit - 3, limit))
  assert_true(nearly_done.record(tail[0]).is_complete())
}

///|
test "empty file and zero request budget" {
  let empty = @transfer.ResumePlan::new(0)
  assert_true(empty.is_complete())
  assert_eq(empty.next_requests(max_chunk=1, max_requests=4).length(), 0)
  let pending = @transfer.ResumePlan::new(2)
  assert_eq(pending.next_requests(max_chunk=1, max_requests=0).length(), 0)
}

///|
test "out-of-bounds receipts and invalid budgets report typed errors" {
  let plan = @transfer.ResumePlan::new(5)
  let too_long = @spans.Span::new(2, 6)
  let invalid_size = Ok(@transfer.ResumePlan::new(-1)) catch { e => Err(e) }
  assert_true(invalid_size is Err(NegativeSize(-1)))
  let invalid_part = Ok(plan.record(too_long)) catch { e => Err(e) }
  guard invalid_part is Err(OutsideObject(part)) else {
    fail("expected receipt rejection")
  }
  assert_true(part == too_long)
  assert_eq(plan.received_bytes(), 0L)
  let invalid_chunk = Ok(plan.next_requests(max_chunk=0, max_requests=0)) catch {
    e => Err(e)
  }
  assert_true(invalid_chunk is Err(InvalidChunkSize(0)))
  let invalid_budget = Ok(plan.next_requests(max_chunk=1, max_requests=-2)) catch {
    e => Err(e)
  }
  assert_true(invalid_budget is Err(NegativeRequestCount(-2)))
}
