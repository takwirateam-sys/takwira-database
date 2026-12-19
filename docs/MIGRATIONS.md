# Workflow des migrations

## Baseliner le projet existant (une seule fois)

Le projet a été créé et modifié manuellement avant que le dépôt existe. L'historique Supabase est vide. Le fichier `supabase/migrations/20261219170000_baseline_snapshot.sql` représente l'état actuel reconstitué.

1. Faire une sauvegarde Supabase indépendante.
2. Relire la baseline et comparer avec l'état réel.
3. Installer Supabase CLI et lier le projet :
   ```bash
   supabase login
   supabase link --project-ref yamfnmlgykmbrqwqatjw
   ```
4. Vérifier la commande et la version de migration :
   ```bash
   supabase migration list
   ```
5. Après validation seulement, marquer la baseline comme déjà appliquée (ne pas exécuter son SQL sur le projet existant) :
   ```bash
   supabase migration repair --status applied 20261219170000
   ```
6. Vérifier à nouveau :
   ```bash
   supabase migration list
   supabase db diff
   ```

Si le diff n'est pas vide ou si la commande n'est pas disponible dans la version installée, arrêter et analyser avant toute action.

## Pour chaque changement futur

Créer un fichier horodaté :
```bash
supabase migration new nom_du_changement
```

Exemple :
`supabase/migrations/20261220100000_add_match_sport_type.sql`

Puis :
- écrire le SQL explicite ;
- examiner les impacts sur les données et RLS ;
- tester sur un environnement de développement / branche Supabase ;
- appliquer au projet selon le processus validé ;
- committer le SQL dans Git ;
- ne jamais éditer une migration déjà appliquée.

## Migration préparée — formats de match
Le fichier `supabase/migrations/20261219180000_add_match_formats_6v6_8v8.sql` ajoute les formats `6v6` et `8v8` aux formats existants `5v5` et `7v7`.

**Important :** l'historique de migrations du projet était absent lors de l'audit. Avant de pousser cette migration, il faut d'abord enregistrer la baseline existante comme déjà appliquée, après sauvegarde et vérification de son contenu :

```bash
supabase migration repair --status applied 20261219170000
supabase migration list
supabase db push
supabase migration list
```

Ne pas exécuter le SQL de la baseline sur la base de production. La migration des formats est versionnée dans GitHub mais n'est pas encore appliquée au projet Supabase.

## Ce qui ne doit pas être fait

- Ne pas faire des changements SQL manuels non tracés dans le Dashboard.
- Ne pas pousser la baseline sur le projet existant avant de l'avoir enregistrée comme appliquée.
- Ne pas utiliser `db reset` sur la production.
- Ne pas committer un dump contenant des données personnelles ou secrets.
