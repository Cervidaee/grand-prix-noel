# Pronostics Karting de Noël — édition 2026

## Fonctionnement
- Les 13 pilotes sont une liste fixe : Mathieu, Maëlle, Florian, Axel, Fanny, Didier, Marine, François, Milan, Brice, Énora, Céline et Renald.
- Les joueurs de pronostics sont indépendants : toute personne peut s'inscrire, même si elle ne participe pas aux courses.
- Deux pronostics de podium sont demandés.
- Barème par course : 10 points pour le pilote à la bonne place, 3 points si le pilote est sur le podium mais à une autre place, 0 sinon.
- Le classement trie les joueurs sur le total des points des deux courses.
- Les résultats officiels sont affichés séparément comme référence.
- Clôture et modification des votes : vendredi 18 décembre 2026 à 23h59 (heure de Paris).
- L'administration permet de saisir et corriger les podiums officiels.

## Installation
1. Ouvre `supabase-setup.sql` dans le SQL Editor de ton projet Supabase et exécute-le.
2. Dans `config.js`, vérifie l'URL du projet et remplace `COLLE_ICI_TA_CLE_ANON` par la clé publique anon/publishable de Supabase.
3. Déploie les fichiers `index.html`, `style.css`, `app.js` et `config.js` sur GitHub Pages.
4. Ouvre le site et teste une inscription, deux pronostics, le classement et l'administration.

## Code administrateur
Code temporaire : `NOEL2026-CHANGE-MOI`.
Change-le après l'installation en remplaçant le hash dans `gp_settings` par un hash calculé dans Supabase, par exemple :
```sql
update public.gp_settings
set setting_value = crypt('TON_NOUVEAU_CODE', gen_salt('bf'))
where setting_key = 'admin_password_hash';
```
Ne mets jamais de clé `service_role` dans `config.js`.

## Important : accès à la modification des votes
Le parcours demandé utilise le prénom seul pour retrouver une participation. C'est pratique pour un jeu privé, mais ce n'est pas une authentification : quelqu'un qui connaît le prénom d'un autre joueur peut sélectionner sa participation et modifier ses pronostics. Pour une protection réelle, il faudrait ajouter un code personnel remis à chaque joueur après son inscription. Si plusieurs participations ont le même prénom, le site affiche les participations correspondantes afin de choisir laquelle retrouver.

## Note de sécurité
Les tables ne sont pas accessibles directement depuis le navigateur ; les opérations passent par des fonctions SQL. Cependant, le mode de récupération par prénom seul reste volontairement peu sécurisé, comme décrit ci-dessus.
