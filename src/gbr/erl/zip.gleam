//// Biblioteca Gleam para compactacao e descompactacao `.zip`
//// via Erlang/OTP 28 `:zip`.

import gleam/bit_array
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

import gbr/erl/zip/option.{
  type What, type ZipError, type ZipOptions, EntryNotFound, InvalidUtf8Entry,
} as zip_option

/// Entrada de arquivo `.zip` com payload binario arbitrario.
/// Adequada tanto para executaveis nativos (`duckdb.exe`) quanto texto.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub type ZipEntry {
  ZipEntry(name: String, content: BitArray)
}

/// Entrada de conveniencia para arquivos puramente textuais (UTF-8).
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub type TextFile {
  TextFile(name: String, content: String)
}

/// Builder opaco para configuracao fluente de operacoes `.zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub opaque type Zip {
  Zip(
    name: String,
    archive: BitArray,
    entries: List(ZipEntry),
    options: Option(ZipOptions),
  )
}

/// Cria um builder `Zip` a partir de entradas de texto UTF-8.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn new(name: String, files: List(TextFile)) -> Zip {
  let entries = list.map(files, entry_from_text)
  Zip(name: name, archive: <<>>, entries: entries, options: None)
}

/// Alias ergonomico para criar um builder `Zip` a partir de `TextFile`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn from_text_files(name: String, files: List(TextFile)) -> Zip {
  new(name, files)
}

/// Cria um builder `Zip` a partir de entradas binarias (`ZipEntry`).
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn from_entries(name: String, entries: List(ZipEntry)) -> Zip {
  Zip(name: name, archive: <<>>, entries: entries, options: None)
}

/// Cria um builder `Zip` a partir de um arquivo `.zip` ja carregado em memoria.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn from_archive(archive: BitArray) -> Zip {
  Zip(name: "memory.zip", archive: archive, entries: [], options: None)
}

/// Converte um `TextFile` em `ZipEntry` codificado em UTF-8.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn entry_from_text(file: TextFile) -> ZipEntry {
  ZipEntry(name: file.name, content: bit_array.from_string(file.content))
}

/// Converte um `ZipEntry` em `TextFile`, validando a codificacao UTF-8.
///
/// Proveniencia: [ADR-0083 / REQ-003, REQ-005]
pub fn entry_to_text(entry: ZipEntry) -> Result(TextFile, ZipError) {
  use text <- result.try(
    bit_array.to_string(entry.content)
    |> result.replace_error(InvalidUtf8Entry(entry.name)),
  )
  Ok(TextFile(name: entry.name, content: text))
}

/// Ativa a opcao `memory` no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_memory(zip: Zip) -> Zip {
  map_options(zip, zip_option.with_memory)
}

/// Ativa a opcao `cooked` no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_cooked(zip: Zip) -> Zip {
  map_options(zip, zip_option.with_cooked)
}

/// Ativa a opcao `verbose` no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_verbose(zip: Zip) -> Zip {
  map_options(zip, zip_option.with_verbose)
}

/// Define comentario no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_comment(zip: Zip, comment: String) -> Zip {
  map_options(zip, zip_option.with_comment(_, comment))
}

/// Define diretorio de trabalho (`cwd`) no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_cwd(zip: Zip, cwd: String) -> Zip {
  map_options(zip, zip_option.with_cwd(_, cwd))
}

/// Define politica de compressao (`What`) no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_compress(zip: Zip, what: What) -> Zip {
  map_options(zip, zip_option.with_compress(_, what))
}

/// Define politica de descompressao (`What`) no builder `Zip`.
///
/// Proveniencia: [ADR-0083 / REQ-002]
pub fn with_uncompress(zip: Zip, what: What) -> Zip {
  map_options(zip, zip_option.with_uncompress(_, what))
}

/// Compacta as entradas configuradas no builder `Zip` de acordo com `options`.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn zip(zip: Zip) -> Result(BitArray, ZipError) {
  ffi_zip_binary(zip.name, zip.entries, zip.options)
}

/// Descompacta o buffer `.zip` configurado no builder `Zip` de acordo com
/// `options`.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn unzip(zip: Zip) -> Result(List(ZipEntry), ZipError) {
  ffi_unzip_binary(zip.archive, zip.options)
}

/// Compacta uma lista de `ZipEntry` utilizando as `options` fornecidas.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn zip_binary(
  name: String,
  entries: List(ZipEntry),
  options: Option(ZipOptions),
) -> Result(BitArray, ZipError) {
  ffi_zip_binary(name, entries, options)
}

/// Descompacta um buffer `.zip` (`BitArray`) utilizando as `options`
/// fornecidas.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn unzip_binary(
  archive: BitArray,
  options: Option(ZipOptions),
) -> Result(List(ZipEntry), ZipError) {
  ffi_unzip_binary(archive, options)
}

/// Atalho direto para compactar uma lista de `ZipEntry` em memoria.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn zip_memory(
  name: String,
  entries: List(ZipEntry),
) -> Result(BitArray, ZipError) {
  from_entries(name, entries)
  |> with_memory()
  |> zip()
}

/// Atalho direto para descompactar um `.zip` em memoria (`BitArray`)
/// em uma lista de `ZipEntry`.
///
/// Proveniencia: [ADR-0083 / REQ-003]
pub fn unzip_memory(archive: BitArray) -> Result(List(ZipEntry), ZipError) {
  from_archive(archive)
  |> with_memory()
  |> unzip()
}

/// Localiza uma entrada pelo nome exato ou caminho normalizado dentro de uma
/// lista de `ZipEntry`.
///
/// Proveniencia: [ADR-0083 / REQ-004, REQ-005]
pub fn find_entry(
  entries: List(ZipEntry),
  target_name: String,
) -> Result(ZipEntry, ZipError) {
  let normalized_target = normalize_entry_path(target_name)
  entries
  |> list.find(fn(entry) {
    normalize_entry_path(entry.name) == normalized_target
  })
  |> result.replace_error(EntryNotFound(target_name))
}

/// Extrai diretamente o payload binario (`BitArray`) de uma entrada
/// especifica a partir de um buffer `.zip` em memoria.
///
/// Proveniencia: [ADR-0083 / REQ-004, REQ-005]
pub fn extract_entry_from_memory(
  archive: BitArray,
  target_name: String,
) -> Result(BitArray, ZipError) {
  use entries <- result.try(unzip_memory(archive))
  use entry <- result.try(find_entry(entries, target_name))
  Ok(entry.content)
}

fn map_options(zip: Zip, updater: fn(ZipOptions) -> ZipOptions) -> Zip {
  let current_options = option.unwrap(zip.options, zip_option.new())
  Zip(..zip, options: Some(updater(current_options)))
}

fn normalize_entry_path(path: String) -> String {
  string.replace(in: path, each: "\\", with: "/")
}

@external(erlang, "zip_ffi", "zip_binary")
fn ffi_zip_binary(
  name: String,
  entries: List(ZipEntry),
  options: Option(ZipOptions),
) -> Result(BitArray, ZipError)

@external(erlang, "zip_ffi", "unzip_binary")
fn ffi_unzip_binary(
  archive: BitArray,
  options: Option(ZipOptions),
) -> Result(List(ZipEntry), ZipError)
