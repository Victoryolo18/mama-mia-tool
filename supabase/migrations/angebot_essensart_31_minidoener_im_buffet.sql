-- Mini-Döner auch im Buffet wählbar, im bestehenden Block "Fingerfood dazu" (Victor, 04.12.2026).
-- Anlass: MAZ-Artikel vom 03.12.2026 stellt die Mini-Döner heraus; im Buffet fehlten sie seit Migration 30.
--
-- Was passiert:
--   Jeder Buffet-Block "Fingerfood dazu" (Typ zusatz, Gruppe fingerfood) bekommt zusätzlich die Gruppe mini_doener.
--   Preis: Der Generator nimmt für ein Gericht den Preis seiner eigenen Gruppe (angebotspreis.js, zusatzPreis).
--   Mini-Döner kosten also die 4,50 € aus Menü → Aufpreise → "Mini-Döner-Platte" → "Als Extra je Gericht",
--   die übrigen Häppchen weiter den Preis der Gruppe Fingerfood. Ein Preis an einer Stelle.
-- Was NICHT passiert: kein neuer Block, keine Preisänderung, keine bestehende Anfrage. Exklusiv hat keinen
--   Block "Fingerfood dazu" (Migration 19) und bleibt unverändert.
--
-- Zuerst im TEST-Projekt. Läuft als Ganzes oder gar nicht; ein zweiter Lauf ändert nichts.

begin;

update public.paket_gruppen b
set gruppen = b.gruppen || array['mini_doener']
from public.pakete p
where p.id = b.paket_id
  and p.essensart = 'buffet'
  and b.typ = 'zusatz'
  and 'fingerfood' = any (b.gruppen)
  and not 'mini_doener' = any (b.gruppen);

do $$
declare
  n integer;
begin
  if not exists (select 1 from public.gruppen where slug = 'mini_doener') then
    raise exception 'Gruppe mini_doener fehlt. Erst Migration 30 ausführen.';
  end if;

  select count(*) into n from public.paket_gruppen b
  join public.pakete p on p.id = b.paket_id and p.essensart = 'buffet'
  where b.typ = 'zusatz' and 'fingerfood' = any (b.gruppen) and not 'mini_doener' = any (b.gruppen);
  if n > 0 then
    raise exception '% Buffet-Blöcke "Fingerfood dazu" ohne Mini-Döner.', n;
  end if;
end;
$$;

commit;

-- Prüfen (Ausgabe zeigen): je Buffet-Paket und Gruppe im Block "Fingerfood dazu" eine Zeile mit Preis
select p.name as paket, b.label, g.slug as gruppe, g.aufpreis_je_gericht as preis_pro_person
from public.paket_gruppen b
join public.pakete p on p.id = b.paket_id
join public.gruppen g on g.slug = any (b.gruppen)
where p.essensart = 'buffet' and b.typ = 'zusatz'
order by p.name, g.slug
limit 50;
