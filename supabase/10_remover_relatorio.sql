-- Mr. Report – 10: remover relatório (aba Relatórios)
-- Rode uma vez no SQL Editor do Supabase, depois do 08 (pode rodar de novo).
--
--  * Administrador e técnico (nas fazendas dele) podem remover um relatório da lista.
--  * Se era o PDF em uso naquele dia, o dia sai das análises (consumos, médias, alertas, gráficos).
--  * O robô passa a ignorar esse e-mail (não grava de novo). O PDF continua no Gmail e pode ser baixado;
--    para voltar o dia às análises, envie o PDF de novo pelo "Inserir PDF".

do $$ begin
  if to_regclass('public.arquivos') is null then raise exception 'Rode antes o 08_relatorios.sql'; end if;
end $$;

alter table public.arquivos add column if not exists removido_em  timestamptz;
alter table public.arquivos add column if not exists removido_por text;

create or replace function public.remover_relatorio(p_token text, p_id bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare s public.sessoes; a public.arquivos; quem text; tirou_dia boolean := false;
begin
  s := public._exige(p_token, array['adm', 'tecnico']);
  select * into a from public.arquivos where id = p_id;
  if a.id is null or not public._acessa(s, a.fazenda_id) then raise exception 'arquivo_inexistente' using errcode = 'P0001'; end if;
  if a.removido_em is not null then return jsonb_build_object('ja_removido', true); end if;
  quem := public._autor(s);
  -- era o PDF usado naquele dia: o dia sai das análises
  if exists (select 1 from public.relatorios where fazenda_id = a.fazenda_id and data_ref = a.data_ref and message_id = a.chave) then
    delete from public.baias_dia where fazenda_id = a.fazenda_id and data_ref = a.data_ref;
    delete from public.relatorios where fazenda_id = a.fazenda_id and data_ref = a.data_ref;
    tirou_dia := true;
  end if;
  update public.arquivos set removido_em = now(), removido_por = quem where id = a.id;
  -- o robô não grava de novo este e-mail
  insert into public.coleta_log(fazenda_id, status, detalhe, ref)
  values (a.fazenda_id, 'ignorado', 'relatório de ' || coalesce(to_char(a.data_ref, 'DD/MM/YYYY'), '?') || ' removido por ' || quem, a.chave);
  return jsonb_build_object('tirou_dia', tirou_dia, 'data_ref', a.data_ref);
end $$;

-- lista com os removidos (aparecem riscados, com quem removeu)
create or replace function public.listar_arquivos(p_token text, p_fazenda text)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform public._exige(p_token, array['adm', 'tecnico', 'leitor'], p_fazenda);
  return (select coalesce(jsonb_agg(jsonb_build_object(
            'id', a.id, 'data_ref', a.data_ref, 'nome', a.nome, 'origem', a.origem, 'enviado_por', a.enviado_por,
            'recebido_em', a.recebido_em, 'sistema', a.sistema, 'tamanho', a.tamanho,
            'disponivel', a.conteudo is not null, 'no_email', a.no_email, 'guardar_ate', a.guardar_ate,
            'pedido_status', a.pedido_status, 'pedido_detalhe', a.pedido_detalhe,
            'removido_em', a.removido_em, 'removido_por', a.removido_por,
            'em_uso', a.removido_em is null and exists (select 1 from public.relatorios r where r.fazenda_id = a.fazenda_id and r.data_ref = a.data_ref and r.message_id = a.chave)
          ) order by a.data_ref desc nulls last, a.recebido_em desc), '[]')
          from (select * from public.arquivos where fazenda_id = p_fazenda order by data_ref desc nulls last, recebido_em desc limit 400) a);
end $$;

revoke execute on function public.remover_relatorio(text, bigint), public.listar_arquivos(text, text) from public, anon, authenticated;
grant execute on function public.remover_relatorio(text, bigint), public.listar_arquivos(text, text) to anon;
notify pgrst, 'reload schema';
