# Données, sauvegardes et secrets

Ce dépôt est actuellement public. Il contient le schéma et les requêtes SQL, pas les données personnelles de production.

## À versionner
- DDL des tables, index, contraintes et fonctions.
- Politiques RLS, triggers et grants.
- Configuration non sensible des buckets.
- Données de référence fictives ou explicitement publiques, si nécessaires.
- Types TypeScript générés.

## À ne jamais committer
- Export complet de `auth.users` ou des profils réels.
- Noms, numéros de téléphone, e-mails, avatars ou réservations rattachés à des personnes réelles.
- Clés `service_role`, clés privées, tokens, mots de passe ou chaînes de connexion.
- Fichiers réels du Storage.
- Dumps SQL contenant des données de production.

## Sauvegarde des données réelles
Les sauvegardes complètes doivent rester dans un emplacement privé et protégé (backup Supabase / stockage chiffré avec accès limité). Elles ne doivent pas être placées dans ce dépôt public.

Pour les données nécessaires aux tests, créer un `supabase/seed.sql` avec uniquement des données fictives et des identifiants de test.
