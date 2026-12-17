import gleam/option.{Some}
import gleeunit
import gleeunit/should

import gbr/erl/zip.{TextFile, ZipEntry}
import gbr/erl/zip/option.{
  ArchiveCorrupted, EntryNotFound, InvalidUtf8Entry, WhatAll, WhatExtensions,
  WhatNone, ZipOperationFailed,
} as zip_option

pub fn main() -> Nil {
  gleeunit.main()
}

// Traceability: [ADR-0083 / REQ-001]
pub fn option_builders_and_error_descriptions_test() {
  let options =
    zip_option.new()
    |> zip_option.with_memory()
    |> zip_option.with_cooked()
    |> zip_option.with_verbose()
    |> zip_option.with_comment("gbr/zip release")
    |> zip_option.with_cwd("/tmp")
    |> zip_option.with_compress(WhatAll)
    |> zip_option.with_compress(WhatNone)
    |> zip_option.with_uncompress(WhatExtensions([".txt", ".json"]))

  zip_option.is_memory(options)
  |> should.be_true()

  zip_option.is_cooked(options)
  |> should.be_true()

  zip_option.is_verbose(options)
  |> should.be_true()

  zip_option.comment(options)
  |> should.equal(Some("gbr/zip release"))

  zip_option.cwd(options)
  |> should.equal(Some("/tmp"))

  zip_option.compress(options)
  |> should.equal(Some(WhatNone))

  zip_option.uncompress(options)
  |> should.equal(Some(WhatExtensions([".txt", ".json"])))

  zip_option.describe_error(ArchiveCorrupted("bad_central_directory"))
  |> should.equal("Archive corrupted: bad_central_directory")

  zip_option.describe_error(EntryNotFound("bin/duckdb.exe"))
  |> should.equal("Zip entry not found: bin/duckdb.exe")

  zip_option.describe_error(InvalidUtf8Entry("bin/duckdb.exe"))
  |> should.equal("Invalid UTF-8 content in zip entry: bin/duckdb.exe")

  zip_option.describe_error(ZipOperationFailed("einval"))
  |> should.equal("Zip operation failed: einval")
}

// Traceability: [ADR-0083 / REQ-002]
pub fn fluent_builder_configuration_test() {
  let text_files = [
    TextFile(name: "docs/readme.txt", content: "Hello Gleam ZIP!"),
    TextFile(name: "config/settings.json", content: "{\"in_memory\":true}"),
  ]

  let archive =
    zip.from_text_files("bundle.zip", text_files)
    |> zip.with_memory()
    |> zip.with_cooked()
    |> zip.with_verbose()
    |> zip.with_comment("created in memory")
    |> zip.with_cwd(".")
    |> zip.with_compress(WhatAll)
    |> zip.with_uncompress(WhatAll)
    |> zip.zip()
    |> should.be_ok()

  let entries =
    zip.from_archive(archive)
    |> zip.with_memory()
    |> zip.with_uncompress(WhatAll)
    |> zip.unzip()
    |> should.be_ok()

  let readme_entry =
    zip.find_entry(entries, "docs/readme.txt")
    |> should.be_ok()

  zip.entry_to_text(readme_entry)
  |> should.equal(
    Ok(TextFile(name: "docs/readme.txt", content: "Hello Gleam ZIP!")),
  )
}

// Traceability: [ADR-0083 / REQ-003]
pub fn zip_and_unzip_memory_roundtrip_test() {
  let raw_exec_bytes = <<0, 255, 128, 137, 80, 78, 71>>
  let binary_entry = ZipEntry(name: "bin/duckdb.exe", content: raw_exec_bytes)
  let text_entry =
    zip.entry_from_text(TextFile(
      name: "manifest.txt",
      content: "duckdb-cli=1.5.2",
    ))

  let archive =
    zip.zip_memory("duckdb_cli.zip", [binary_entry, text_entry])
    |> should.be_ok()

  let unpacked =
    zip.unzip_memory(archive)
    |> should.be_ok()

  unpacked
  |> should.equal([binary_entry, text_entry])

  let builder_archive =
    zip.from_entries("duckdb_builder.zip", [binary_entry])
    |> zip.with_memory()
    |> zip.zip()
    |> should.be_ok()

  let builder_unpacked =
    zip.unzip_memory(builder_archive)
    |> should.be_ok()

  builder_unpacked
  |> should.equal([binary_entry])

  let memory_options = Some(zip_option.with_memory(zip_option.new()))
  let direct_binary_archive =
    zip.zip_binary("duckdb_direct.zip", [binary_entry], memory_options)
    |> should.be_ok()

  zip.unzip_binary(direct_binary_archive, memory_options)
  |> should.equal(Ok([binary_entry]))
}

// Traceability: [ADR-0083 / REQ-004]
pub fn find_and_extract_surgical_entry_test() {
  let exec_payload = <<0, 255, 128, 137, 80, 78, 71>>
  let entries = [
    zip.entry_from_text(TextFile(name: "LICENSE", content: "Apache-2.0")),
    ZipEntry(name: "bin/duckdb.exe", content: exec_payload),
  ]

  let archive =
    zip.zip_memory("release.zip", entries)
    |> should.be_ok()

  // Extracao cirurgica usando separador POSIX
  zip.extract_entry_from_memory(archive, "bin/duckdb.exe")
  |> should.equal(Ok(exec_payload))

  // Extracao e busca cirurgica normalizando separador Windows (\ -> /)
  zip.extract_entry_from_memory(archive, "bin\\duckdb.exe")
  |> should.equal(Ok(exec_payload))

  zip.find_entry(entries, "bin\\duckdb.exe")
  |> should.equal(Ok(ZipEntry(name: "bin/duckdb.exe", content: exec_payload)))

  // Normalizacao reversa quando a entrada foi registrada com separador Windows
  let win_entries = [ZipEntry(name: "bin\\duckdb.exe", content: exec_payload)]
  zip.find_entry(win_entries, "bin/duckdb.exe")
  |> should.equal(Ok(ZipEntry(name: "bin\\duckdb.exe", content: exec_payload)))
}

// Traceability: [ADR-0083 / REQ-005]
pub fn error_handling_for_corrupt_or_missing_test() {
  let corrupted_payload = <<"not-a-valid-zip-binary-header">>

  case zip.unzip_memory(corrupted_payload) {
    Error(ArchiveCorrupted(_)) -> Nil
    _other -> should.fail()
  }

  let valid_entry =
    zip.entry_from_text(TextFile(name: "hello.txt", content: "world"))
  let valid_archive =
    zip.zip_memory("valid.zip", [valid_entry])
    |> should.be_ok()

  zip.extract_entry_from_memory(valid_archive, "missing/entry.txt")
  |> should.equal(Error(EntryNotFound("missing/entry.txt")))

  zip.find_entry([valid_entry], "missing/entry.txt")
  |> should.equal(Error(EntryNotFound("missing/entry.txt")))

  let non_utf8_entry =
    ZipEntry(name: "bin/duckdb.exe", content: <<0, 255, 128, 137, 80, 78, 71>>)

  zip.entry_to_text(non_utf8_entry)
  |> should.equal(Error(InvalidUtf8Entry("bin/duckdb.exe")))
}

// Traceability: [ADR-0083 / REQ-006]
pub fn clean_code_and_otp_atom_correctness_test() {
  let files = [
    TextFile(name: "notes.txt", content: "compressed text payload"),
    TextFile(name: "raw.dat", content: "uncompressed data payload"),
  ]

  let archive =
    zip.new("selective.zip", files)
    |> zip.with_memory()
    |> zip.with_compress(WhatExtensions([".txt"]))
    |> zip.with_uncompress(WhatExtensions([".txt"]))
    |> zip.zip()
    |> should.be_ok()

  let extracted =
    zip.extract_entry_from_memory(archive, "notes.txt")
    |> should.be_ok()

  extracted
  |> should.equal(<<"compressed text payload":utf8>>)
}
