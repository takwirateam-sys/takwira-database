# Tâches planifiées (pg_cron)

> État vérifié le 20 décembre 2026 sur le projet Supabase TAKWIRA (`yamfnmlgykmbrqwqatjw`) et comparé aux migrations du dépôt.
>
> Cette page décrit les tâches présentes dans `cron.job` au moment de la vérification. Le fuseau pg_cron du projet a été vérifié : `GMT` (UTC). Le nettoyage programmé à 03:30 UTC correspond à 04:30 en France métropolitaine en hiver et 05:30 en été.

## Vue d'ensemble

| Nom du job | Fréquence | Rôle |
|---|---:|---|
| `takwira-match-reminders` | Chaque minute | Crée les notifications internes de rappel de match une heure avant le début. |
| `takwira-process-push-outbox` | Chaque minute | Appelle l'Edge Function `process-notifications` pour traiter la file des notifications push. |
| `takwira-notification-outbox-retention` | Tous les jours à 03:30 | Supprime les anciennes lignes de la file technique `notification_outbox`. |

Les trois jobs étaient actifs lors de la vérification.

## 1. `takwira-match-reminders`

- **Planning :** `* * * * *` (chaque minute).
- **Commande :** `select public.dispatch_match_reminders();`
- **Migration d'origine :** `20261220122648_complete_internal_notification_events.sql`.
- **Ajustement du délai :** `20261220123000_change_match_reminder_to_one_hour.sql`, puis version avec clé d'idempotence dans `20261220134749_notification_push_delivery_and_outbox_retention.sql`.

### Fonctionnement

À chaque exécution, la fonction recherche les matchs :
- dont le statut est `published` ;
- dont le début est dans la fenêtre comprise entre 59 et 60 minutes à partir de maintenant.

Elle cible uniquement les joueurs ayant une réservation `confirmed`. Pour chacun, elle appelle `public.emit_internal_notification(...)` avec le type `match_reminder`.

La clé d'événement comprend le match, le joueur et le créneau UTC du début du match. Elle permet d'éviter de créer plusieurs fois le même rappel si le job repasse dans la fenêtre.

La création de la notification interne est distincte de son envoi push : si le template et les préférences autorisent le push et qu'un appareil actif existe, le trigger `notifications_enqueue_push` ajoute ensuite un travail dans `notification_outbox`.

## 2. `takwira-process-push-outbox`

- **Planning :** `* * * * *` (chaque minute).
- **Commande :** appel HTTP via `pg_net` vers `/functions/v1/process-notifications`.
- **Edge Function :** `process-notifications` (présente et active lors de la vérification).
- **Migration :** `20261220134749_notification_push_delivery_and_outbox_retention.sql`.

### Fonctionnement

Le job appelle l'Edge Function. Celle-ci :
1. réclame jusqu'à 100 éléments éligibles via `public.claim_notification_outbox(100)` ;
2. envoie les messages aux services Expo Push ;
3. enregistre les tickets Expo et programme la vérification ultérieure des reçus ;
4. marque les éléments traités, attendus, ignorés ou en échec ;
5. réessaie les erreurs temporaires selon une stratégie de backoff, avec un maximum de cinq tentatives d'envoi.

Les délais de retry définis dans la fonction sont de 1 minute, 5 minutes, 15 minutes puis 1 heure. La vérification des reçus Expo est planifiée 15 minutes après la réception d'un ticket. Les erreurs temporaires de reçu peuvent être vérifiées à nouveau ; les tokens signalés `DeviceNotRegistered` sont désactivés.

### Récupération des traitements interrompus

La migration `20261220135108_notification_push_worker_recovery.sql` étend `claim_notification_outbox` : une ligne restée en statut `processing` depuis plus de 10 minutes peut être réclamée à nouveau. Cela évite qu'un arrêt de l'Edge Function laisse définitivement une ligne bloquée.

## 3. `takwira-notification-outbox-retention`

- **Planning :** `30 3 * * *` (tous les jours à 03:30).
- **Migration :** `20261220134749_notification_push_delivery_and_outbox_retention.sql`.

### Fonctionnement

Le job exécute un DELETE sur `public.notification_outbox` :
- statut `processed` et `processed_at` antérieur à 30 jours ;
- statut `failed` et `processed_at` antérieur à 90 jours.

Il s'agit uniquement de la rétention de la **file technique d'envoi push**. Ce job ne supprime pas les notifications visibles dans la boîte de réception de l'application (`public.notifications`), ni les templates, les traductions ou les tokens des appareils.

Les lignes `pending`, `processing` et `awaiting_receipt` ne sont pas ciblées par cette règle.

## Ce qui n'est pas un cron

Les autres événements de notification sont déclenchés par des triggers PostgreSQL lors d'événements métier, et non par une tâche planifiée :
- promotion depuis la liste d'attente ;
- annulation, report ou modification d'un match ;
- résultat de présence/absence ;
- déverrouillage ou mise à jour de la fiabilité du joueur.

Ces triggers appellent le moteur de création des notifications internes. Le trigger `notifications_enqueue_push` ajoute éventuellement les messages à la file push.

## Vérification et exploitation

Pour lister les tâches actuellement enregistrées :

```sql
select jobid, jobname, schedule, command, active
from cron.job
order by jobname;
```

Pour consulter les exécutions récentes :

```sql
select jobid, runid, status, return_message, start_time, end_time
from cron.job_run_details
order by start_time desc
limit 50;
```

Pour examiner les réponses HTTP de l'appel à l'Edge Function :

```sql
select id, status_code, error_msg, created
from net._http_response
order by created desc
limit 50;
```

Un statut `succeeded` de pg_cron signifie que la commande SQL du job s'est exécutée. Pour le job push, il faut également contrôler le code HTTP de `net._http_response` et les logs de l'Edge Function. Un ticket Expo confirme l'acceptation du message par Expo, pas nécessairement son affichage sur le téléphone.

### État observé lors de l'audit du 20/12/2026

- `takwira-match-reminders` : exécutions récentes en statut `succeeded`.
- `takwira-process-push-outbox` : exécutions récentes en statut `succeeded`; les appels HTTP enregistrés vers l'Edge Function répondaient `200`.
- `takwira-notification-outbox-retention` : aucune ligne d'exécution n'était encore présente dans `cron.job_run_details` au moment de l'audit. Le job était bien enregistré et actif, mais son premier passage quotidien n'était donc pas encore confirmé.

## Migrations associées

- `20261220122648_complete_internal_notification_events.sql` — événements internes et cron de rappel initial.
- `20261220123000_change_match_reminder_to_one_hour.sql` — rappel à une heure du match.
- `20261220134749_notification_push_delivery_and_outbox_retention.sql` — outbox push, worker planifié et rétention.
- `20261220135108_notification_push_worker_recovery.sql` — récupération des lignes `processing` abandonnées.
- `20261220135137_notification_push_token_validation.sql` — validation des tokens push.

## Notes de maintenance

- Ne pas modifier manuellement une tâche sans reporter le changement dans une nouvelle migration versionnée.
- Conserver des clés d'événement déterministes pour éviter les doublons lors des exécutions fréquentes.
- Ne pas confondre l'état d'exécution de pg_cron, la réponse HTTP de l'Edge Function et le reçu Expo : ce sont trois niveaux de suivi différents.
- La durée de conservation de cette page concerne `notification_outbox` uniquement. Toute politique de conservation de `notifications` doit être spécifiée séparément.
