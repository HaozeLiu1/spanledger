///|
/// Invalid object size, a receipt beyond the object, or an invalid request budget.
#derive(Eq, Debug)
pub(all) suberror TransferError {
  NegativeSize(Int64)
  OutsideObject(@spans.Span)
  InvalidChunkSize(Int64)
  NegativeRequestCount(Int32)
}

///|
/// Confirmed byte coverage for one object of known length.
/// Offset zero is the first byte. Receipts refer to durable bytes and each
/// plan is an immutable snapshot, so callers can retain a previous plan.
pub struct ResumePlan {
  total_bytes : Int64
  priv receipts : @spans.SpanSet
}

///|
/// Start with no confirmed bytes. An empty object is complete immediately.
pub fn ResumePlan::new(total_bytes : Int64) -> ResumePlan raise TransferError {
  guard total_bytes >= 0 else { raise NegativeSize(total_bytes) }
  { total_bytes, receipts: @spans.SpanSet::empty(), }
}

///|
/// Record a confirmed half-open range. Repeated or overlapping confirmations
/// count shared bytes once. A receipt extending past the end fails atomically.
pub fn ResumePlan::record(
  self : ResumePlan,
  part : @spans.Span,
) -> ResumePlan raise TransferError {
  guard part.start >= 0 && part.end <= self.total_bytes else {
    raise OutsideObject(part)
  }
  { ..self, receipts: self.receipts.add(part), }
}

///|
/// Count distinct confirmed bytes.
pub fn ResumePlan::received_bytes(self : ResumePlan) -> Int64 {
  self.receipts.covered_length()
}

///|
/// True once the full object is covered, including an object of length zero.
pub fn ResumePlan::is_complete(self : ResumePlan) -> Bool {
  self.received_bytes() == self.total_bytes
}

///|
/// Read confirmed ranges in ascending order for persisting a checkpoint.
/// To resume, start a plan of the same size and replay these ranges with
/// `record`. Callers must check the object identity/version before replay.
pub fn ResumePlan::confirmed(self : ResumePlan) -> Iter[@spans.Span] {
  self.receipts.iter()
}

///|
/// Plan up to `max_requests` missing chunks in ascending offset order.
/// `max_chunk` must be positive and `max_requests` may be zero. Work stops
/// as soon as the request budget is spent, even for a very large missing
/// tail. Repeating a call returns the same chunks until receipts change.
pub fn ResumePlan::next_requests(
  self : ResumePlan,
  max_chunk~ : Int64,
  max_requests~ : Int32,
) -> Array[@spans.Span] raise TransferError {
  guard max_chunk > 0 else { raise InvalidChunkSize(max_chunk) }
  guard max_requests >= 0 else { raise NegativeRequestCount(max_requests) }
  let requests : Array[@spans.Span] = []
  if max_requests == 0 || self.total_bytes == 0 {
    return requests
  }
  // Positive size guarantees a valid nonempty window.
  let window = try! @spans.Span::new(0, self.total_bytes)
  for hole in self.receipts.iter_gaps(window) {
    let mut cursor = hole.start
    while cursor < hole.end {
      // Subtract before adding so that a chunk ending at Int64's maximum
      // is safe even when max_chunk is larger than the remaining length.
      let stop = cursor + (hole.end - cursor).min(max_chunk)
      requests.push(try! @spans.Span::new(cursor, stop))
      if requests.length() == max_requests {
        return requests
      }
      cursor = stop
    }
  }
  requests
}
