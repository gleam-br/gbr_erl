//// Compactacao e extracao `.tar` / `.tar.gz` 100% em memoria
//// via `:erl_tar` da stdlib Erlang/OTP.

import gleam/list
import gleam/result

import gbr/erl/zip.{type ZipEntry}

/// Erros algebricos de operacoes `.tar` e `.tar.gz`.
pub type TarError {
  TarArchiveCorrupted(reason: String)
  TarOperationFailed(reason: String)
}

/// Descreve um `TarError` em mensagem legivel.
pub fn describe_error(error: TarError) -> String {
  case error {
    TarArchiveCorrupted(reason) -> "Tar archive corrupted: " <> reason
    TarOperationFailed(reason) -> "Tar operation failed: " <> reason
  }
}

/// Compacta entradas binarias em um arquivo `.tar` em memoria RAM.
pub fn create_memory(entries: List(ZipEntry)) -> Result(BitArray, TarError) {
  ffi_create(entries, False)
}

/// Compacta entradas binarias em um arquivo `.tar.gz` em memoria RAM.
pub fn create_gz_memory(entries: List(ZipEntry)) -> Result(BitArray, TarError) {
  ffi_create(entries, True)
}

/// Extrai entradas de um buffer `.tar` em memoria RAM.
pub fn extract_memory(archive: BitArray) -> Result(List(ZipEntry), TarError) {
  ffi_extract(archive, False)
}

/// Extrai entradas de um buffer `.tar.gz` em memoria RAM.
pub fn extract_gz_memory(
  archive: BitArray,
) -> Result(List(ZipEntry), TarError) {
  ffi_extract(archive, True)
}

/// Lista apenas os nomes das entradas de um buffer `.tar.gz` em memoria.
pub fn list_gz_names(archive: BitArray) -> Result(List(String), TarError) {
  use entries <- result.map(extract_gz_memory(archive))
  list.map(entries, fn(entry: ZipEntry) { entry.name })
}

@external(erlang, "zip_tar_ffi", "create_memory")
fn ffi_create(
  entries: List(ZipEntry),
  compressed: Bool,
) -> Result(BitArray, TarError)

@external(erlang, "zip_tar_ffi", "extract_memory")
fn ffi_extract(
  archive: BitArray,
  compressed: Bool,
) -> Result(List(ZipEntry), TarError)
