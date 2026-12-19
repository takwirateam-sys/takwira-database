# Privilèges SQL observés

Inventaire des privilèges de tables lu dans `information_schema.role_table_grants` le 19/12/2026. Ces droits SQL s'ajoutent aux politiques RLS ; une politique ne donne pas à elle seule le privilège SQL manquant.

| Table | anon | authenticated | service_role |
|---|---|---|---|
| admins | REFERENCES, TRIGGER, TRUNCATE | REFERENCES, SELECT, TRIGGER, TRUNCATE | REFERENCES, TRIGGER, TRUNCATE |
| match_goals | — | SELECT | REFERENCES, TRIGGER, TRUNCATE |
| matches | — | DELETE, INSERT, SELECT, UPDATE | DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE |
| pitches | — | DELETE, INSERT, SELECT, UPDATE | DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE |
| profiles | — | INSERT, SELECT, UPDATE | DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE |
| reservations | — | SELECT | DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE |
| venues | — | DELETE, INSERT, SELECT, UPDATE | DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE |

Les droits de propriétaire `postgres` ne sont pas détaillés dans le tableau fonctionnel ci-dessus. La baseline reproduit les droits explicites observés pour `anon`, `authenticated` et `service_role`.

Ne pas élargir ces privilèges sans justification. Après chaque changement de rôle ou de politique, contrôler les deux couches :
1. privilèges SQL (`GRANT` / `REVOKE`) ;
2. politiques RLS (`USING` / `WITH CHECK`).
