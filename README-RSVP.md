# Base RSVP (Supabase)

Sans configuration, le formulaire fonctionne quand même mais **n'enregistre rien** : la carte d'invité affiche « À envoyer » et propose WhatsApp / copier. Pour enregistrer les réponses :

1. Créez un projet sur https://supabase.com (gratuit).
2. Supabase › **SQL Editor** › collez tout `supabase/schema.sql` › **Run**. Le script peut être relancé sans risque.
3. Supabase › **Project Settings › API** : copiez **Project URL** et la clé **anon public**.
4. Dans `index.html`, `CONFIG.rsvp` :
   ```js
   supabaseUrl: "https://xxxx.supabase.co",
   supabaseAnonKey: "eyJ...",          // clé anon (publique) — jamais la clé service_role
   weddingSlug: "yasmine-2026"
   ```
5. Voir les réponses : Supabase › Table editor › vue **`rsvp_overview`** (nom, présence, accompagnant, plat, régime, boisson, chanson, moments, message, nombre de modifications).

## Variables / clés
| Nom | Où | Secret ? |
|---|---|---|
| `supabaseUrl` | `CONFIG.rsvp` | non |
| `supabaseAnonKey` | `CONFIG.rsvp` | non (clé publique, protégée par RLS) |

Aucune autre variable d'environnement. Ne mettez jamais la clé `service_role` dans le site.

## Sécurité
- RLS activé et aucun droit sur les tables pour `anon` : les invités ne peuvent ni lire ni écrire les tables directement.
- Tout passe par `submit_rsvp(slug, payload, token)` (validation côté serveur, date limite, moments autorisés) et `get_rsvp(token)`.
- Chaque réponse a un jeton secret (gardé dans le navigateur de l'invité) : renvoyer avec le même jeton **met à jour** au lieu de créer un doublon.

## Si vous changez le programme
Les `id` de `CONFIG.events` avec `rsvp:true` doivent exister dans `wedding_events.code` (fin de `schema.sql`, rendu `rsvp_selectable = true`). Modifiez les deux puis relancez le script.

## Date limite
`weddings.rsvp_deadline` (dans `schema.sql`) — après cette date, le serveur refuse l'envoi et le site affiche un message.
