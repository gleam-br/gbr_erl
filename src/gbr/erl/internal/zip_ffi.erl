%% Proveniencia: [ADR-0083 / REQ-003, REQ-005, REQ-006]
-module(zip_ffi).

-export([zip_binary/3, unzip_binary/2]).

zip_binary(NameBin, Entries, OptionsOpt) ->
    NameStr = unicode:characters_to_list(NameBin),
    ErlFiles = [
        {unicode:characters_to_list(EntryName), ContentBin}
        || {zip_entry, EntryName, ContentBin} <- Entries
    ],
    ErlOpts = zip_options_to_erl(OptionsOpt),
    case zip:zip(NameStr, ErlFiles, ErlOpts) of
        {ok, {_OutName, ArchiveBin}} when is_binary(ArchiveBin) ->
            {ok, ArchiveBin};
        {ok, ArchiveBin} when is_binary(ArchiveBin) ->
            {ok, ArchiveBin};
        {ok, FileName} when is_list(FileName) ->
            {ok, unicode:characters_to_binary(FileName)};
        {error, Reason} ->
            {error, {zip_operation_failed, format_reason(Reason)}}
    end.

unzip_binary(ArchiveBin, OptionsOpt) when is_binary(ArchiveBin) ->
    ErlOpts = unzip_options_to_erl(OptionsOpt),
    case zip:unzip(ArchiveBin, ErlOpts) of
        {ok, FileList} when is_list(FileList) ->
            Entries = lists:map(fun to_zip_entry/1, FileList),
            {ok, Entries};
        {error, Reason} ->
            {error, {archive_corrupted, format_reason(Reason)}}
    end.

to_zip_entry({NameChars, ContentBin}) when is_binary(ContentBin) ->
    NameBin = unicode:characters_to_binary(NameChars),
    {zip_entry, NameBin, ContentBin};
to_zip_entry(NameChars) when is_list(NameChars) ->
    NameBin = unicode:characters_to_binary(NameChars),
    {zip_entry, NameBin, <<>>}.

zip_options_to_erl(none) ->
    [];
zip_options_to_erl({some, ZipOptions}) ->
    {
        zip_options,
        Memory,
        Cooked,
        Verbose,
        CommentOpt,
        CwdOpt,
        CompressOpt,
        UncompressOpt
    } = ZipOptions,
    Acc0 = [],
    Acc1 = add_bool_opt(Memory, memory, Acc0),
    Acc2 = add_bool_opt(Cooked, cooked, Acc1),
    Acc3 = add_bool_opt(Verbose, verbose, Acc2),
    Acc4 = add_str_opt(CommentOpt, comment, Acc3),
    Acc5 = add_str_opt(CwdOpt, cwd, Acc4),
    Acc6 = add_what_opt(CompressOpt, compress, Acc5),
    add_what_opt(UncompressOpt, uncompress, Acc6).

unzip_options_to_erl(none) ->
    [];
unzip_options_to_erl({some, ZipOptions}) ->
    {
        zip_options,
        Memory,
        Cooked,
        Verbose,
        _CommentOpt,
        CwdOpt,
        _CompressOpt,
        _UncompressOpt
    } = ZipOptions,
    Acc0 = [],
    Acc1 = add_bool_opt(Memory, memory, Acc0),
    Acc2 = add_bool_opt(Cooked, cooked, Acc1),
    Acc3 = add_bool_opt(Verbose, verbose, Acc2),
    add_str_opt(CwdOpt, cwd, Acc3).

add_bool_opt(true, Atom, Acc) ->
    [Atom | Acc];
add_bool_opt(false, _Atom, Acc) ->
    Acc.

add_str_opt({some, ValueBin}, Key, Acc) ->
    [{Key, unicode:characters_to_list(ValueBin)} | Acc];
add_str_opt(none, _Key, Acc) ->
    Acc.

add_what_opt({some, What}, Key, Acc) ->
    [{Key, what_to_erl(What)} | Acc];
add_what_opt(none, _Key, Acc) ->
    Acc.

what_to_erl(what_all) ->
    all;
what_to_erl(what_none) ->
    [];
what_to_erl({what_extensions, Exts}) ->
    [unicode:characters_to_list(E) || E <- Exts].

format_reason(Reason) when is_atom(Reason) ->
    atom_to_binary(Reason, utf8);
format_reason(Reason) ->
    unicode:characters_to_binary(io_lib:format("~p", [Reason])).
