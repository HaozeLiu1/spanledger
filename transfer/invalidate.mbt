///|
/// Mark bytes for reacquisition after the caller detects a failed integrity
/// check. Bytes outside the damaged interval retain their confirmation.
pub fn ResumePlan::invalidate(
  self : ResumePlan,
  damaged : @spans.Span,
) -> ResumePlan raise TransferError {
  guard damaged.end <= self.total_bytes else { raise OutsideObject(damaged) }
  { ..self, receipts: self.receipts.remove(damaged), }
}
