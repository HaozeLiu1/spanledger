///|
/// Metadata expected by the caller differs from a stored checkpoint, or the
/// document is malformed. Errors never expose a partially restored plan.
#derive(Eq, Debug)
pub(all) suberror CheckpointError {
  InvalidIdentity
  IdentityMismatch
  MalformedCheckpoint(String)
}

///|
/// Serialize a restart checkpoint for a specific object and version.
/// The caller supplies the stable object key and an immutable version, such
/// as a content hash. All sizes and endpoints are decimal JSON strings.
pub fn ResumePlan::encode_checkpoint(
  self : ResumePlan,
  object_key~ : String,
  version~ : String,
) -> String raise CheckpointError {
  guard object_key != "" && version != "" else { raise InvalidIdentity }
  let ranges : Array[Json] = []
  for part in self.confirmed() {
    ranges.push(
      Json::array([decimal_value(part.start), decimal_value(part.end)]),
    )
  }
  let document : Json = {
    "format": "spanledger/1",
    "object": Json::string(object_key),
    "version": Json::string(version),
    "size": decimal_value(self.total_bytes),
    "ranges": Json::array(ranges),
  }
  document.stringify()
}

///|
fn decimal_value(offset : Int64) -> Json {
  Json::string(offset.to_string())
}

///|
fn read_decimal(text : String) -> Int64 raise CheckpointError {
  // A nonnegative Int64 has at most 19 decimal digits.
  guard text.length() > 0 && text.length() <= 19 else {
    raise MalformedCheckpoint("invalid decimal length")
  }
  let n = @string.parse_int64(text, radix=10) catch {
    _ => raise MalformedCheckpoint("invalid decimal offset")
  }
  guard n >= 0 && n.to_string() == text else {
    raise MalformedCheckpoint("noncanonical decimal offset")
  }
  n
}

///|
/// Restore coverage after confirming the current object's key, version and
/// byte size. Invalid syntax, unexpected fields, duplicate keys and
/// uncoalesced or out-of-order receipts are rejected.
pub fn ResumePlan::decode_checkpoint(
  source : String,
  object_key~ : String,
  version~ : String,
  total_bytes~ : Int64,
) -> ResumePlan raise CheckpointError {
  guard object_key != "" && version != "" && total_bytes >= 0 else {
    raise InvalidIdentity
  }
  let document = @json.parse(source, reject_duplicate_keys=true) catch {
    _ => raise MalformedCheckpoint("invalid JSON")
  }
  guard document is Object(fields) && fields.length() == 5 else {
    raise MalformedCheckpoint("expected five checkpoint fields")
  }
  guard fields
    is {
      "format": String("spanledger/1"),
      "object": String(key),
      "version": String(revision),
      "size": String(size),
      "ranges": Array(ranges),
      ..
    } else {
    raise MalformedCheckpoint("unexpected checkpoint fields or format")
  }
  let saved_size = read_decimal(size)
  guard key == object_key && revision == version && saved_size == total_bytes else {
    raise IdentityMismatch
  }
  let parts = []
  for range in ranges {
    guard range is Array([String(start), String(end)]) else {
      raise MalformedCheckpoint("expected a pair of decimal offsets")
    }
    let start = read_decimal(start)
    let end = read_decimal(end)
    guard end <= total_bytes else {
      raise MalformedCheckpoint("receipt extends beyond the object")
    }
    let span = @spans.Span::new(start, end) catch {
      _ => raise MalformedCheckpoint("empty or reversed receipt")
    }
    parts.push(span)
  }
  guard @spans.SpanSet::from_sorted(parts) is Some(receipts) else {
    raise MalformedCheckpoint("receipts must be strictly ordered and coalesced")
  }
  { total_bytes, receipts, }
}
