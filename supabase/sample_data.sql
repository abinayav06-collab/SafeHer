-- OPTIONAL: 100 made-up incidents around Tamil Nadu cities, for testing safe routes.
-- Run after schema.sql. Delete them later with:  delete from public."Report" where description like 'Reported % area. Exercise caution.';

with cities(idx, name, lat, lng) as (
  values
    (1, 'Chennai',         13.0827, 80.2707),
    (2, 'Coimbatore',      11.0168, 76.9558),
    (3, 'Madurai',          9.9252, 78.1198),
    (4, 'Tiruchirappalli', 10.7905, 78.7047),
    (5, 'Salem',           11.6643, 78.1460),
    (6, 'Tirunelveli',      8.7139, 77.7567),
    (7, 'Vellore',         12.9165, 79.1325)
),
types(idx, name) as (
  values
    (1, 'Harassment'),
    (2, 'Robbery'),
    (3, 'Poor Lighting'),
    (4, 'Assault'),
    (5, 'Suspicious Activity')
),
picks as (
  select g,
         1 + floor(random() * 7)::int as city_idx,
         1 + floor(random() * 5)::int as type_idx
  from generate_series(1, 100) g
)
insert into public."Report" (incident_type, location, description, lat, lng)
select t.name,
       c.name || ' Sector ' || floor(random() * 100)::int,
       'Reported ' || lower(t.name) || ' in ' || c.name || ' area. Exercise caution.',
       c.lat + (random() - 0.5) * 0.15,
       c.lng + (random() - 0.5) * 0.15
from picks p
join cities c on c.idx = p.city_idx
join types  t on t.idx = p.type_idx;
