# Grand Prix de Noël — Site de pronostics

Site statique prêt pour **GitHub Pages**, avec sauvegarde partagée via **Supabase**.

## Ce que le site permet

- 13 participants préchargés.
- Deux courses, avec pronostic du podium (1er, 2e, 3e) pour chacune.
- Un pronostic par personne et par course, modifiable tant que la course n'est pas verrouillée.
- Vue récapitulative de tous les pronostics.
- Espace organisateur protégé par un second code : saisie des résultats et verrouillage des courses.
- Classement automatique : 10 points par position exacte, 3 points si le pilote est dans le podium mais à une autre place, 0 sinon.
- Données enregistrées dans Supabase : elles sont partagées entre tous les téléphones et ordinateurs.

## 1. Créer la base Supabase

1. Crée un projet sur https://supabase.com/ (le forfait gratuit suffit pour ce petit site).
2. Dans le tableau de bord, ouvre **SQL Editor** puis **New query**.
3. Ouvre `supabase-setup.sql` dans ce dossier.
4. **Avant de lancer le SQL**, remplace `NOEL2026` et `ADMIN-CHANGE-MOI` par deux codes différents et difficiles à deviner.
5. Exécute tout le script.
6. Dans **Project Settings > API**, récupère :
   - l'URL du projet ;
   - la clé publique `anon` (ou `publishable`).
7. Ne copie jamais la clé `service_role` dans le site.

> Si tu relances le script après avoir modifié les codes, la ligne initiale ne sera pas remplacée à cause de `on conflict do nothing`. Utilise alors les deux requêtes `update` commentées à la fin du SQL pour changer les hash, ou crée un nouveau projet Supabase.

## 2. Connecter le site à Supabase

Ouvre `config.js` et remplace les valeurs :

```js
window.GP_CONFIG = {
  SUPABASE_URL: "https://xxxxxxxx.supabase.co",
  SUPABASE_ANON_KEY: "eyJ..."
};
```

La clé publique est prévue pour être utilisée dans un site web. La sécurité des opérations est assurée côté base par les fonctions SQL et les codes d'accès. **Ne publie jamais de clé `service_role`.**

## 3. Publier sur GitHub Pages

1. Connecte-toi sur https://github.com/.
2. Clique sur **New repository**.
3. Nomme le dépôt `grand-prix-noel` et choisis **Public** (nécessaire pour GitHub Pages gratuit sur un compte GitHub Free).
4. Envoie les fichiers du dossier à la racine du dépôt : `index.html`, `style.css`, `app.js`, `config.js`, `supabase-setup.sql`, `README.md`.
5. Dans le dépôt, va dans **Settings > Pages**.
6. Dans **Build and deployment**, choisis **Deploy from a branch**.
7. Choisis la branche `main` et le dossier `/ (root)`, puis clique sur **Save**.
8. Attends la publication : GitHub affiche l'adresse de ton site dans la page Pages, généralement `https://TON-PSEUDO.github.io/grand-prix-noel/`.

## 4. Utiliser le site

- Partage l'adresse GitHub Pages et le **code du groupe** aux 13 participants.
- Garde le **code administrateur** pour toi.
- Chaque personne choisit son prénom, puis son podium pour la course 1 et la course 2.
- Les pronostics sont modifiables jusqu'au verrouillage de chaque course.
- Après une course, l'organisateur saisit les trois vrais premiers, puis verrouille la course.
- Le classement se met à jour automatiquement après l'enregistrement du résultat.

## À savoir

- Le site n'impose pas de compte personnel : les prénoms sont une liste fixe. Le code de groupe sert de barrière simple, pas d'identification forte. Une personne qui connaît ce code peut techniquement enregistrer un pronostic sous le prénom d'un autre participant.
- Les données sont sauvegardées dans Supabase, pas seulement dans le navigateur.
- Le site charge la bibliothèque Supabase depuis jsDelivr et les polices depuis Google Fonts : une connexion Internet est nécessaire.
- Les codes d'accès sont envoyés au service Supabase pour être vérifiés ; les hash sont stockés en base, pas les codes en clair.
- Pour une protection plus forte contre l'usurpation d'identité, il faudrait ajouter une authentification individuelle ou un code PIN par participant.
