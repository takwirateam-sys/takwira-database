-- TAKWIRA — Optional Google Maps destination for each match.
-- The link is stored on the match because an organizer may choose a specific
-- entrance or meeting point even when the stadium is shared by other matches.

alter table public.matches
  add column if not exists google_maps_url text;

alter table public.matches
  drop constraint if exists matches_google_maps_url_check;

alter table public.matches
  add constraint matches_google_maps_url_check
  check (
    google_maps_url is null
    or google_maps_url ~* '^https://(maps\.app\.goo\.gl/|goo\.gl/maps/|maps\.google\.[a-z.]+/|([a-z0-9-]+\.)?google\.[a-z.]+/maps([/?#]|$))'
  );

comment on column public.matches.google_maps_url is
  'Optional HTTPS Google Maps share link shown in the mobile match details.';
