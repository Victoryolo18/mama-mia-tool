-- Mini-Döner nicht mehr als Häppchen im Fingerfood, sondern als Platte unter den Extras (Jana, 29.11.2026:
-- "Ist sonst zu aufwändig").
--
-- Was passiert:
--   1. Das Gericht "Mini-Döner" wird abgeschaltet (aktiv = false, nicht gelöscht). Kunden können es in keinem
--      Paket mehr wählen. Alte Anfragen behalten es, dort steht der Name.
--   2. Zwei neue Extras: "Mini-Döner-Platte klassisch" und "Mini-Döner-Platte griechisch", je ab 10 Stück,
--      7 % MwSt (Speise), ohne Preis im Katalog. Den Preis trägt Jana wie bei den anderen Extras in der Anfrage ein.
-- Was NICHT passiert: keine Preise, keine Pakete, keine Anfrage wird angefasst.
--
-- Bricht ab, wenn Mini-Döner fester Teil eines aktiven Pakets ist oder ein Auswahl-Block danach zu wenige
-- Gerichte hätte (dieselbe Prüfung wie im CRM beim Abschalten).
-- Zuerst im TEST-Projekt ausführen. Läuft als Ganzes oder gar nicht; ein zweiter Lauf ändert nichts.

begin;

do $$
declare
  n integer;
begin
  select count(*) into n
  from public.paket_gruppen b
  join public.pakete p on p.id = b.paket_id and p.aktiv
  join public.gerichte g on g.id = b.fix_gericht_id
  where b.typ = 'fix' and b.aktiv and g.name = 'Mini-Döner';
  if n > 0 then
    raise exception 'Mini-Döner ist in % aktiven Paketen fester Teil. Erst dort ersetzen.', n;
  end if;

  select count(*) into n
  from public.paket_gruppen b
  join public.pakete p on p.id = b.paket_id and p.aktiv
  where b.typ = 'wahl' and b.aktiv
    and (select count(distinct g.id)
         from public.gerichte g
         join public.gericht_gruppen gg on gg.gericht_id = g.id
         where g.aktiv and g.name <> 'Mini-Döner' and gg.gruppe = any (b.gruppen)) < b.min_auswahl;
  if n > 0 then
    raise exception 'Ohne Mini-Döner hätten % Auswahl-Blöcke zu wenige Gerichte.', n;
  end if;
end;
$$;

update public.gerichte set aktiv = false where name = 'Mini-Döner' and aktiv;

insert into public.zusatzwuensche (label, label_en, label_ru, beschreibung, beschreibung_en, beschreibung_ru, reihenfolge, aktiv, mwst_prozent)
select x.label, x.label_en, x.label_ru, x.beschreibung, x.beschreibung_en, x.beschreibung_ru,
       coalesce((select max(reihenfolge) from public.zusatzwuensche), 0) + x.nr, true, 7
from (values
  (1, 'Mini-Döner-Platte klassisch', 'Mini doner platter, classic', 'Плато мини-дёнеров, классика',
      'Mit Hühnchen, Salat, Rotkohl, Gurke, Tomate und Kräutersoße. Ab 10 Stück.',
      'With chicken, lettuce, red cabbage, cucumber, tomato and herb sauce. From 10 pieces.',
      'С курицей, салатом, краснокочанной капустой, огурцом, помидором и соусом с травами. От 10 штук.'),
  (2, 'Mini-Döner-Platte griechisch', 'Mini doner platter, Greek style', 'Плато мини-дёнеров по-гречески',
      'Mit Huhn, Salat, Tomate, Gurke, roten Zwiebeln und Tzatziki. Ab 10 Stück.',
      'With chicken, lettuce, tomato, cucumber, red onion and tzatziki. From 10 pieces.',
      'С курицей, салатом, помидором, огурцом, красным луком и дзадзики. От 10 штук.')
) as x(nr, label, label_en, label_ru, beschreibung, beschreibung_en, beschreibung_ru)
where not exists (select 1 from public.zusatzwuensche z where z.label = x.label);

commit;

-- Prüfen (Ausgabe zeigen): Mini-Döner aus, die zwei Platten am Ende der Extras
select name, aktiv from public.gerichte where name = 'Mini-Döner';
select label, beschreibung, reihenfolge, aktiv, mwst_prozent from public.zusatzwuensche order by reihenfolge;
