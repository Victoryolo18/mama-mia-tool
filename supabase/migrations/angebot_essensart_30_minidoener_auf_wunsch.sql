-- Mini-Döner als Gericht mit Aufpreis im Fingerfood statt unter den Extras (Victor, 30.11.2026).
-- Migration 29 hat die Platten irrtümlich als Extras angelegt. Gemeint war: Der Kunde kann sie im Fingerfood
-- zusätzlich wählen und zahlt dafür einen Aufpreis pro Person (wie "Fingerfood dazu" beim Buffet).
-- Bei mindestens 10 Gästen heißt das: mindestens 10 Stück.
--
-- Was passiert:
--   1. Die Extras "Mini-Döner-Platte klassisch" und "Mini-Döner-Platte griechisch" werden ausgeblendet
--      (aktiv = false, nicht gelöscht; eine Anfrage, die sie schon enthält, behält die Zeile).
--   2. Neue Gruppe "mini_doener" (Mini-Döner-Platte) OHNE Preis.
--   3. Zwei neue Gerichte in dieser Gruppe: Mini-Döner klassisch und Mini-Döner griechisch, mit Zutaten im Namen.
--   4. In jedem Fingerfood-Paket ein Block "Mini-Döner-Platte" (Auf Wunsch, mit Aufpreis) am Ende.
-- Solange die Gruppe keinen Preis hat, zeigt der Generator den Block nicht (angebotspreis.js, zusatzPreis).
-- Den Preis trägt Jana im CRM ein: Menü → Aufpreise → Zeile "Mini-Döner-Platte" → Spalte "Als Extra" (pro Person).
-- Was NICHT passiert: kein Preis, keine bestehende Anfrage, das alte Gericht "Mini-Döner" bleibt aus.
--
-- Zuerst im TEST-Projekt. Läuft als Ganzes oder gar nicht; ein zweiter Lauf legt nichts doppelt an.

begin;

update public.zusatzwuensche set aktiv = false
where label in ('Mini-Döner-Platte klassisch', 'Mini-Döner-Platte griechisch') and aktiv;

insert into public.gruppen (slug, label, label_einzahl, label_en, label_ru, label_einzahl_en, label_einzahl_ru,
                            aufpreis_plus_eins, aufpreis_je_gericht, reihenfolge)
select 'mini_doener', 'Mini-Döner-Platte', 'Mini-Döner', 'Mini doner platter', 'Плато мини-дёнеров',
       'Mini doner', 'Мини-дёнер', null, null,
       coalesce((select max(reihenfolge) from public.gruppen), 0) + 10
where not exists (select 1 from public.gruppen where slug = 'mini_doener');

with liste (name, name_en, name_ru) as (
  values
    ('Mini-Döner klassisch (Hühnchen, Salat, Rotkohl, Gurke, Tomate, Kräutersoße)',
     'Mini doner, classic (chicken, lettuce, red cabbage, cucumber, tomato, herb sauce)',
     'Мини-дёнер классический (курица, салат, краснокочанная капуста, огурец, помидор, соус с травами)'),
    ('Mini-Döner griechisch (Huhn, Salat, Tomate, Gurke, rote Zwiebeln, Tzatziki)',
     'Mini doner, Greek style (chicken, lettuce, tomato, cucumber, red onion, tzatziki)',
     'Мини-дёнер по-гречески (курица, салат, помидор, огурец, красный лук, дзадзики)')
),
neu as (
  insert into public.gerichte (name, name_en, name_ru, kategorie, unterkategorie, vegetarisch, aktiv)
  select l.name, l.name_en, l.name_ru, 'vorspeise', 'haeppchen', false, true
  from liste l
  where not exists (select 1 from public.gerichte g where g.name = l.name)
  returning id
)
insert into public.gericht_gruppen (gericht_id, gruppe)
select id, 'mini_doener' from neu;

insert into public.paket_gruppen (paket_id, label, label_en, label_ru, gruppen, typ, min_auswahl, max_auswahl, reihenfolge)
select p.id, 'Mini-Döner-Platte', 'Mini doner platter', 'Плато мини-дёнеров', array['mini_doener'], 'zusatz', 0, 2,
       coalesce((select max(b.reihenfolge) from public.paket_gruppen b where b.paket_id = p.id), 0) + 10
from public.pakete p
where p.essensart = 'fingerfood'
  and not exists (select 1 from public.paket_gruppen b where b.paket_id = p.id and 'mini_doener' = any (b.gruppen));

do $$
declare
  n integer;
begin
  select count(*) into n from public.gerichte g
  join public.gericht_gruppen gg on gg.gericht_id = g.id and gg.gruppe = 'mini_doener'
  where g.aktiv;
  if n <> 2 then
    raise exception 'Erwartet 2 Mini-Döner in der Gruppe, gefunden %.', n;
  end if;

  select count(*) into n from public.pakete p
  where p.essensart = 'fingerfood'
    and not exists (select 1 from public.paket_gruppen b where b.paket_id = p.id and 'mini_doener' = any (b.gruppen));
  if n > 0 then
    raise exception '% Fingerfood-Pakete ohne Block Mini-Döner-Platte.', n;
  end if;
end;
$$;

commit;

-- Prüfen (Ausgabe zeigen): Extras aus, ein Block je Fingerfood-Paket, zwei Gerichte
select label, aktiv from public.zusatzwuensche where label like 'Mini-Döner%';
select p.name as paket, b.label, b.typ, b.max_auswahl, b.reihenfolge
from public.paket_gruppen b join public.pakete p on p.id = b.paket_id
where 'mini_doener' = any (b.gruppen) order by p.name;
select g.name, g.aktiv from public.gerichte g
join public.gericht_gruppen gg on gg.gericht_id = g.id and gg.gruppe = 'mini_doener';
