//// BDD Red Phase — [BDD-0001 / EARS-0001 REQ-0001-06..07]

import gleeunit/should

import gbr/erl/zip.{TextFile, ZipEntry}
import gbr/erl/zip/tar

pub fn tar_gz_memory_roundtrip_test() {
  let bin = <<1, 2, 3, 4, 255>>
  let entries = [
    ZipEntry(name: "bin/collector.bin", content: bin),
    zip.entry_from_text(TextFile(name: "version.txt", content: "2.6.0175")),
  ]

  let archive =
    tar.create_gz_memory(entries)
    |> should.be_ok()

  let unpacked =
    tar.extract_gz_memory(archive)
    |> should.be_ok()

  unpacked
  |> should.equal(entries)
}

pub fn tar_gz_corrupted_returns_typed_error_test() {
  let bad = <<"not-a-tar-gz":utf8>>

  case tar.extract_gz_memory(bad) {
    Error(tar.TarArchiveCorrupted(_)) -> Nil
    _other -> should.fail()
  }
}
