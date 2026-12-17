//// Tipos algebricos e builder puro de opcoes para o modulo `:zip`
//// da stdlib do Erlang/OTP 28.

import gleam/option.{type Option, None, Some}

/// Politica de selecao de entradas para compressao ou descompressao.
pub type What {
  /// Aplica a todas as entradas do arquivo zip (`all`).
  WhatAll
  /// Nao aplica a nenhuma entrada (`[]`).
  WhatNone
  /// Aplica apenas as extensoes informadas (ex.: `[".txt", ".json"]`).
  WhatExtensions(List(String))
}

/// Configuracao algebrica imutavel para operacoes `zip:zip/3` e `zip:unzip/2`.
/// Evita o antipadrao de proplists (`List(ZipOption)`), tornando estados
/// duplicados ou contraditorios irrepresentaveis.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub opaque type ZipOptions {
  ZipOptions(
    memory: Bool,
    cooked: Bool,
    verbose: Bool,
    comment: Option(String),
    cwd: Option(String),
    compress: Option(What),
    uncompress: Option(What),
  )
}

/// Erros algebricos retornados pelas operacoes de `gbr/zip`.
pub type ZipError {
  /// O buffer binario fornecido nao e um arquivo `.zip` valido.
  ArchiveCorrupted(reason: String)
  /// A entrada solicitada pelo nome nao existe dentro do `.zip`.
  EntryNotFound(entry_name: String)
  /// Uma entrada de texto contem bytes que nao sao UTF-8 valido.
  InvalidUtf8Entry(entry_name: String)
  /// Falha geral reportada pelo modulo `:zip` do Erlang/OTP.
  ZipOperationFailed(reason: String)
}

/// Inicializa o builder `ZipOptions` com valores padrao desativados.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn new() -> ZipOptions {
  ZipOptions(
    memory: False,
    cooked: False,
    verbose: False,
    comment: None,
    cwd: None,
    compress: None,
    uncompress: None,
  )
}

/// Ativa a opcao `memory` no builder `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_memory(options: ZipOptions) -> ZipOptions {
  ZipOptions(..options, memory: True)
}

/// Ativa a opcao `cooked` no builder `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_cooked(options: ZipOptions) -> ZipOptions {
  ZipOptions(..options, cooked: True)
}

/// Ativa a opcao `verbose` no builder `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_verbose(options: ZipOptions) -> ZipOptions {
  ZipOptions(..options, verbose: True)
}

/// Define um comentario para o arquivo `.zip` no builder `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_comment(options: ZipOptions, text: String) -> ZipOptions {
  ZipOptions(..options, comment: Some(text))
}

/// Define o diretorio de trabalho (`cwd`) no builder `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_cwd(options: ZipOptions, directory: String) -> ZipOptions {
  ZipOptions(..options, cwd: Some(directory))
}

/// Define a politica de compressao (`{compress, What}`) em `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_compress(options: ZipOptions, what: What) -> ZipOptions {
  ZipOptions(..options, compress: Some(what))
}

/// Define a politica de descompressao (`{uncompress, What}`) em `ZipOptions`.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn with_uncompress(options: ZipOptions, what: What) -> ZipOptions {
  ZipOptions(..options, uncompress: Some(what))
}

/// Informa se a opcao `memory` esta ativa em `ZipOptions`.
pub fn is_memory(options: ZipOptions) -> Bool {
  options.memory
}

/// Informa se a opcao `cooked` esta ativa em `ZipOptions`.
pub fn is_cooked(options: ZipOptions) -> Bool {
  options.cooked
}

/// Informa se a opcao `verbose` esta ativa em `ZipOptions`.
pub fn is_verbose(options: ZipOptions) -> Bool {
  options.verbose
}

/// Retorna o comentario configurado em `ZipOptions`, se houver.
pub fn comment(options: ZipOptions) -> Option(String) {
  options.comment
}

/// Retorna o diretorio de trabalho (`cwd`) configurado em `ZipOptions`.
pub fn cwd(options: ZipOptions) -> Option(String) {
  options.cwd
}

/// Retorna a politica de compressao configurada em `ZipOptions`.
pub fn compress(options: ZipOptions) -> Option(What) {
  options.compress
}

/// Retorna a politica de descompressao configurada em `ZipOptions`.
pub fn uncompress(options: ZipOptions) -> Option(What) {
  options.uncompress
}

/// Converte um `ZipError` em uma mensagem legivel para logs e diagnosticos.
///
/// Proveniencia: [ADR-0083 / REQ-001]
pub fn describe_error(error: ZipError) -> String {
  case error {
    ArchiveCorrupted(reason) -> "Archive corrupted: " <> reason
    EntryNotFound(name) -> "Zip entry not found: " <> name
    InvalidUtf8Entry(name) -> "Invalid UTF-8 content in zip entry: " <> name
    ZipOperationFailed(reason) -> "Zip operation failed: " <> reason
  }
}
