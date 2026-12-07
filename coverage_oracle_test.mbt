///|
/// Compare sparse ledgers to a dense six-byte reference model. Every possible
/// initial coverage, every nonempty receipt and every query window are tested.
test "exhaustive six-byte coverage oracle" {
  let width = 6
  for mask in 0..<64 {
    let mut baseline = @spanledger.SpanSet::empty()
    for bit in 0..<width {
      if ((mask >> bit) & 1) != 0 {
        baseline = baseline.add(
          @spanledger.Span::new(bit.to_int64(), (bit + 1).to_int64()),
        )
      }
    }
    for left in 0..<width {
      for stop in (left + 1)..<(width + 1) {
        let span = @spanledger.Span::new(left.to_int64(), stop.to_int64())
        let actual = baseline.add(span)
        let expected = Array::makei(width, bit => {
          ((mask >> bit) & 1) != 0 || (left <= bit && bit < stop)
        })
        let mut count = 0L
        for bit in 0..<width {
          assert_eq(actual.contains(bit.to_int64()), expected[bit])
          if expected[bit] {
            count += 1
          }
        }
        assert_eq(actual.covered_length(), count)
        for begin in 0..<width {
          for end in (begin + 1)..<(width + 1) {
            let window = @spanledger.Span::new(begin.to_int64(), end.to_int64())
            let gaps = actual.gaps(window)
            let mut cursor = begin
            for gap in gaps {
              while cursor < end && expected[cursor] {
                cursor += 1
              }
              assert_eq(gap.start, cursor.to_int64())
              while cursor < end && !expected[cursor] {
                cursor += 1
              }
              assert_eq(gap.end, cursor.to_int64())
            }
            while cursor < end && expected[cursor] {
              cursor += 1
            }
            assert_eq(cursor, end)
          }
        }
      }
    }
  }
}
