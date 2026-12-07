///|
test "restart a sparse file beyond JavaScript's safe integer limit" {
  let end = 9223372036854775807L
  let span = @spans.Span::new(9007199254740993L, end)
  let plan = @transfer.ResumePlan::new(end).record(span)
  let object_key = "a/备份/\"part\""
  let version = "rev:7"
  let checkpoint = plan.encode_checkpoint(object_key~, version~)
  let json = @json.parse(checkpoint)
  guard json
    is Object(
      {
        "size": String("9223372036854775807"),
        "ranges": Array(
          [Array([String("9007199254740993"), String("9223372036854775807")])],
        ),
        ..
      },
    ) else {
    fail("64-bit endpoints must be decimal strings")
  }
  let restored = @transfer.ResumePlan::decode_checkpoint(
    checkpoint,
    object_key~,
    version~,
    total_bytes=end,
  )
  assert_eq(restored.confirmed().to_array(), [span])
  assert_eq(restored.received_bytes(), plan.received_bytes())
  assert_eq(restored.encode_checkpoint(object_key~, version~), checkpoint)
}

///|
test "identity changes invalidate a checkpoint even when byte ranges still fit" {
  let saved = @transfer.ResumePlan::new(8)
    .record(@spans.Span::new(1, 2))
    .encode_checkpoint(object_key="file", version="v1")
  for metadata in [("other", "v1", 8L), ("file", "v2", 8L), ("file", "v1", 9L)] {
    let (object_key, version, total_bytes) = metadata
    let result = Ok(
      @transfer.ResumePlan::decode_checkpoint(
        saved,
        object_key~,
        version~,
        total_bytes~,
      ),
    ) catch {
      e => Err(e)
    }
    assert_true(result is Err(IdentityMismatch))
  }
}

///|
test "reject corrupt or noncanonical receipts" {
  let bad_ranges = [
    (
      #|[["0","3"],["2","4"]]
    ),
    (
      #|[["0","3"],["3","4"]]
    ),
    (
      #|[["4","6"],["0","1"]]
    ),
    (
      #|[["0","10"]]
    ),
    (
      #|[["2","2"]]
    ),
    (
      #|[["3","1"]]
    ),
    (
      #|[["-1","2"]]
    ),
    (
      #|[["01","2"]]
    ),
    (
      #|[["0","9223372036854775808"]]
    ),
    (
      #|[[0,2]]
    ),
    (
      #|[["1"]]
    ),
  ]
  for ranges in bad_ranges {
    let source =
      $|{"format":"spanledger/1","object":"file","version":"a","size":"9","ranges":\{ranges}}
    let result = Ok(
      @transfer.ResumePlan::decode_checkpoint(
        source,
        object_key="file",
        version="a",
        total_bytes=9,
      ),
    ) catch {
      e => Err(e)
    }
    guard result is Err(MalformedCheckpoint(_)) else { fail(ranges) }
  }
}

///|
test "reject a malformed envelope and unsupported checkpoint versions" {
  for
    source in [
      "{}",
      (
        #|{"format":"spanledger/2","object":"f","version":"a","size":"0","ranges":[]}
      ),
      (
        #|{"format":"spanledger/1","object":"f","version":"a","size":"0","ranges":[],"extra":true}
      ),
      (
        #|{"format":"spanledger/1","object":"f","version":"a","size":"0","ranges":[],"ranges":[]}
      ),
      (
        #|{"format":"spanledger/1","object":"f","version":"a","size":0,"ranges":[]}
      ),
      (
        #|{"format":"spanledger/1","object":"f","version":"a","size":"00","ranges":[]}
      ),
      "{",
    ] {
    let result = Ok(
      @transfer.ResumePlan::decode_checkpoint(
        source,
        object_key="f",
        version="a",
        total_bytes=0,
      ),
    ) catch {
      e => Err(e)
    }
    guard result is Err(MalformedCheckpoint(_)) else { fail(source) }
  }
}

///|
test "an empty object survives restart and needs a nonempty identity" {
  let empty = @transfer.ResumePlan::new(0)
  let bad_key = Ok(empty.encode_checkpoint(object_key="", version="1")) catch {
    e => Err(e)
  }
  assert_true(bad_key is Err(InvalidIdentity))
  let source = empty.encode_checkpoint(object_key="empty", version="1")
  let restored = @transfer.ResumePlan::decode_checkpoint(
    source,
    object_key="empty",
    version="1",
    total_bytes=0,
  )
  assert_true(restored.is_complete())
  let bad_version = Ok(
    @transfer.ResumePlan::decode_checkpoint(
      source,
      object_key="empty",
      version="",
      total_bytes=0,
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_version is Err(InvalidIdentity))
}
