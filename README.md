# Grand Prix de Noël — Pronostics

## Contenu
- `index.html`, `style.css`, `app.js` : site web
- `config.js` : configuration Supabase
- `supabase-setup.sql` : création de la nouvelle base simplifiée

## 1. Préparer Supabase
1. Ouvre le projet Supabase existant.
2. Va dans **SQL Editor** puis **New query**.
3. Ouvre `supabase-setup.sql`.
4. Avant exécution, remplace `NOEL2026-CHANGE-MOI` par un code administrateur personnel.
5. Exécute le script.

**Attention :** ce script supprime les anciennes tables GP (`gp_participants`, `gp_predictions`, `gp_results`, `gp_config`) et les anciennes fonctions indiquées. Il repart à zéro. Il ne supprime pas les autres tables de ton projet.

## 2. Configurer le site
Dans `config.js`, remplace :
- `https://TON-PROJET.supabase.co` par l'URL de ton projet Supabase ;
- `COLLE_ICI_TA_CLE_ANON` par la clé `anon` / `publishable` publique de Supabase.

Ne mets jamais une clé `service_role` dans le site.

## 3. Publier sur GitHub Pages
1. Remplace les anciens fichiers du dépôt par ceux du ZIP.
2. Enregistre `config.js` avec tes vraies valeurs.
3. Fais Commit puis Push dans GitHub Desktop.
4. Attends le déploiement GitHub Pages puis ouvre le site.

## Fonctionnement
- Les visiteurs saisissent leur prénom.
- Si le prénom existe, ils peuvent reprendre la première participation correspondante ou créer une nouvelle participation avec le même prénom.
- Chaque participation peut enregistrer un podium pour chacune des deux courses.
- Le classement est calculé automatiquement : 10 points pour la position exacte, 3 points si le pilote est sur le podium à une autre place.
- Le bouton Administration demande le code configuré dans le SQL. Le code est vérifié côté serveur à chaque enregistrement des résultats.

## Limites à connaître
Le site n'utilise pas de compte personnel : une personne qui connaît l'identifiant d'une participation peut techniquement tenter de la modifier. Le système est adapté à un jeu privé sans enjeu financier, pas à un scrutin sécurisé.
