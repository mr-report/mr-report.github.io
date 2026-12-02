-- Mr. Report – 09: lista leve dos relatórios de uma fazenda (só datas e quando foram gravados)
-- O app compara com o que tem guardado no aparelho e baixa só os dias que faltam ou foram reenviados,
-- inclusive relatórios antigos enviados depois (ex.: histórico carregado de uma vez).
-- Rode uma vez no SQL Editor do Supabase, depois do 07 (pode rodar de novo).

create or replace function public.lista_relatorios(p_token text, p_fazenda text)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform public._exige(p_token, array['adm', 'tecnico', 'leitor'], p_fazenda);
  return (select coalesce(jsonb_agg(jsonb_build_object('data_ref', data_ref, 'processado_em', processado_em) order by data_ref), '[]')
          from public.relatorios where fazenda_id = p_fazenda);
end $$;

revoke execute on function public.lista_relatorios(text, text) from public, anon, authenticated;
grant execute on function public.lista_relatorios(text, text) to anon;
notify pgrst, 'reload schema';
