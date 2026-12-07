///|
/// Model a downloader that acknowledges bytes only after writing them to its
/// output buffer. All offsets passed here refer to the 16-byte fixture.
fn write_chunk(
  source : Bytes,
  output : Array[Byte],
  part : @spans.Span,
) -> Unit {
  for i in part.start.to_int()..<part.end.to_int() {
    output[i] = source[i]
  }
}

///|
fn resume_download() -> Unit raise {
  let source = b"0123456789abcdef"
  let output : Array[Byte] = Array::make(source.length(), 0)
  let size = source.length().to_int64()
  let mut plan = @transfer.ResumePlan::new(size)
  for (start, end) in [(8L, 12L), (0L, 4L), (8L, 12L)] {
    let part = @spans.Span::new(start, end)
    write_chunk(source, output, part)
    plan = plan.record(part)
  }
  assert_eq(plan.received_bytes(), 8L)
  println("download: 8 of 16 distinct bytes confirmed before interruption")
  let saved = plan.encode_checkpoint(object_key="demo.bin", version="v1")

  // Simulate reopening the same output and serialized metadata after a restart.
  let stale = Ok(
    @transfer.ResumePlan::decode_checkpoint(
      saved,
      object_key="demo.bin",
      version="v2",
      total_bytes=size,
    ),
  ) catch {
    e => Err(e)
  }
  guard stale is Err(IdentityMismatch) else {
    fail("accepted a stale checkpoint")
  }
  println("download: rejected checkpoint for different object version")
  let mut restored = @transfer.ResumePlan::decode_checkpoint(
    saved,
    object_key="demo.bin",
    version="v1",
    total_bytes=size,
  )
  let mut requested = 0L
  while !restored.is_complete() {
    let batch = restored.next_requests(max_chunk=3, max_requests=2)
    guard batch.length() > 0 else {
      fail("unfinished transfer returned no work")
    }
    for part in batch {
      write_chunk(source, output, part)
      requested += part.length()
      restored = restored.record(part)
    }
  }
  assert_eq(requested, 8L)
  assert_eq(Bytes::from_array(output[:]), source)
  println(
    "download: requested 8 missing bytes and verified all 16 output bytes",
  )
}

///|
fn verify_firmware_pages() -> Unit raise {
  // Flash has three 4-byte pages. Only confirmed writes may advance progress.
  let plan = @transfer.ResumePlan::new(12)
    .record(@spans.Span::new(8, 12))
    .record(@spans.Span::new(0, 4))
  let batch = plan.next_requests(max_chunk=4, max_requests=1)
  assert_eq(batch, [@spans.Span::new(4, 8)])
  assert_true(plan.record(batch[0]).is_complete())
  println("firmware: confirmed the missing middle page [4, 8)")
}

///|
fn inspect_cache() -> Unit raise {
  // A reader wants [3, 11) of a cached resource. Fetch only the hole inside it.
  let cached = @spans.SpanSet::empty()
    .add(@spans.Span::new(0, 5))
    .add(@spans.Span::new(9, 14))
  let gaps = cached.gaps(@spans.Span::new(3, 11))
  assert_eq(gaps, [@spans.Span::new(5, 9)])
  println("cache: fetch [5, 9) to serve the requested window [3, 11)")
}

///|
fn main {
  try! resume_download()
  try! verify_firmware_pages()
  try! inspect_cache()
}
