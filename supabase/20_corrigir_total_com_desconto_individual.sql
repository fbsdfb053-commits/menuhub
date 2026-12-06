-- Mantém o desconto individual ao recalcular o total do pedido.
-- O trigger antigo sobrescrevia o total e ignorava pedidos.desconto.
create or replace function public.recalcular_total_com_promocoes()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  new.total := coalesce((
    select sum(ip.quantidade * ip.preco_unitario)
    from public.itens_pedido ip
    where ip.pedido_id = new.id
  ), 0)
  + coalesce(new.taxa_entrega, 0)
  - coalesce(new.desconto, 0);
  if new.total < 0 then
    new.total := 0;
  end if;
  return new;
end
$function$;

-- Corrige os pedidos que já tinham desconto salvo, mas total sem abatimento.
update public.pedidos p
set total = greatest(
  0,
  coalesce((
    select sum(ip.quantidade * ip.preco_unitario)
    from public.itens_pedido ip
    where ip.pedido_id = p.id
  ), 0) + coalesce(p.taxa_entrega, 0) - coalesce(p.desconto, 0)
)
where coalesce(p.desconto, 0) > 0;
