%% Proveniencia: [ADR-0003 / EARS-0001 REQ-0001-06..07]
-module(zip_tar_ffi).

-export([create_memory/2, extract_memory/2]).

create_memory(Entries, Compressed) ->
    try
        Pid = self(),
        WriteFun = fun
            (write, {Handle, Data}) ->
                Pid ! {tar_chunk, Handle, Data},
                ok;
            (position, {_Handle, _Pos}) ->
                {ok, 0};
            (close, _Handle) ->
                ok
        end,
        {ok, TarDesc} = erl_tar:init(make_ref(), write, WriteFun),
        ok = add_entries(TarDesc, Entries),
        ok = erl_tar:close(TarDesc),
        TarBin = iolist_to_binary(drain_chunks([])),
        OutBin = case Compressed of
            true -> zlib:gzip(TarBin);
            false -> TarBin
        end,
        {ok, OutBin}
    catch
        _:Reason ->
            {error, {tar_operation_failed, format_reason(Reason)}}
    end.

add_entries(_TarDesc, []) ->
    ok;
add_entries(TarDesc, [{zip_entry, NameBin, ContentBin} | Rest]) ->
    NameStr = unicode:characters_to_list(NameBin),
    ok = erl_tar:add(TarDesc, ContentBin, NameStr, []),
    add_entries(TarDesc, Rest).

drain_chunks(Acc) ->
    receive
        {tar_chunk, _Handle, Data} ->
            drain_chunks([Data | Acc])
    after 0 ->
        lists:reverse(Acc)
    end.

extract_memory(ArchiveBin, Compressed) when is_binary(ArchiveBin) ->
    Opts = case Compressed of
        true -> [memory, compressed];
        false -> [memory]
    end,
    try erl_tar:extract({binary, ArchiveBin}, Opts) of
        {ok, FileList} when is_list(FileList) ->
            Entries = [to_zip_entry(Item) || Item <- FileList],
            {ok, Entries};
        {error, Reason} ->
            {error, {tar_archive_corrupted, format_reason(Reason)}}
    catch
        _:Reason ->
            {error, {tar_archive_corrupted, format_reason(Reason)}}
    end.

to_zip_entry({NameChars, ContentBin}) when is_binary(ContentBin) ->
    NameBin = unicode:characters_to_binary(NameChars),
    {zip_entry, NameBin, ContentBin};
to_zip_entry(NameChars) when is_list(NameChars) ->
    NameBin = unicode:characters_to_binary(NameChars),
    {zip_entry, NameBin, <<>>}.

format_reason(Reason) when is_atom(Reason) ->
    atom_to_binary(Reason, utf8);
format_reason(Reason) ->
    unicode:characters_to_binary(io_lib:format("~p", [Reason])).
