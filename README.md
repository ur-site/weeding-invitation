# Invitation de mariage · Yasmine Akoubache · 23 décembre 2026 · Ksar Jahan

Site statique : un seul `index.html` (HTML, CSS, JS, sans framework ni build). La configuration est en haut du script : `const CONFIG = {…}` (noms, date et heure, lieu, programme).

## Fichiers
| Fichier | Rôle |
|---|---|
| `index.html` | Tout le site |
| `couple.mp4`, `couple-poster.jpg` | Danse des mariés (boucle) + image affichée pendant le chargement |
| `film1.jpg`, `film2.jpg`, `film3.jpg` | Photos style film |

## Parcours invité
1. Paillettes : brosser, toucher ou souffler (micro) pour les disperser. Bouton « Révéler l'invitation » pour passer.
2. Les mariés dansent, révélés sous les paillettes.
3. Enveloppe → carte d'invitation (dentelle, napperon, perles).
4. « Il était une fois… » : photos style film.
5. Save the date : livret dont on tourne les pages (glisser, toucher, flèches, clavier).
6. La soirée : programme (`CONFIG.events`) — accueil 15:00, dîner 20:00.
7. Le lieu : itinéraire Google Maps (adresse, parking, hébergement, photo si renseignés dans `CONFIG.venue`).
8. Compte à rebours « Jusqu'à nos retrouvailles », « Avec amour, ».

## Déploiement
Mettre les fichiers tels quels sur n'importe quel hébergeur statique (GitHub Pages, Vercel…). Le micro exige https.
