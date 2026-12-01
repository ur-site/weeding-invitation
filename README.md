# Invitation de mariage · Yasmine Akoubache · 23 décembre 2026 · Ksar Jahan

Site statique (un seul `index.html`, sans framework ni build) + base RSVP Supabase.

## Fichiers
| Fichier | Rôle |
|---|---|
| `index.html` | Tout le site (HTML, CSS, JS). La configuration est en haut du script : `const CONFIG = {…}` |
| `couple.mp4`, `couple-poster.jpg` | Danse des mariés (vidéo Kling recadrée, boucle sans coupure) + image pendant le chargement |
| `film1.jpg`, `film2.jpg`, `film3.jpg` | Photos style film (tirées de la vidéo) |
| `supabase/schema.sql` | Tables, sécurité (RLS), fonctions `submit_rsvp` / `get_rsvp`, vue `rsvp_overview`, données du mariage |
| `README-RSVP.md` | Mise en place de la base RSVP |

## Parcours invité
1. Paillettes : surface réelle en canvas. Brosser avec le doigt les efface, toucher révèle depuis le point touché, souffler (micro) les disperse depuis le centre. Bouton « Révéler l'invitation » pour passer.
2. Rideau de velours qui se drape et s'attache avec des embrasses dorées.
3. Les mariés dansent (vidéo HTML5 autoplay/muted/playsinline/loop + poster).
4. Enveloppe → carte d'invitation (dentelle, napperon, perles).
5. « Il était une fois… » : photos style film.
6. Save the date : livret dont on tourne les pages (glisser, toucher, flèches, clavier). Ajout à Google Agenda et fichier `.ics` (Apple / Outlook).
7. La soirée : programme (`CONFIG.events`, masquable avec `showEvening:false`).
8. Le lieu : itinéraire Google Maps, adresse / parking / hébergement si renseignés, photo si `venue.image`.
9. Dress code : satin, velours, sequins, perles ; la palette recolore les tissus (`showDressCode:false` pour masquer).
10. Quelques souhaits + contact cliquable (téléphone, WhatsApp).
11. RSVP complet → carte d'invité avec code, « Modifier ma réponse ».
12. Questions, compte à rebours « Jusqu'à nos retrouvailles », « Avec amour, ».

## Déploiement
Mettre le dossier tel quel sur n'importe quel hébergeur statique (Vercel, Netlify…). Le micro exige **https** (c'est le cas sur Vercel).
