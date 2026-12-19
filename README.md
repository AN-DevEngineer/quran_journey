# QuranJourney

> **Votre compagnon de lecture du Coran : suivi de progression, objectifs, challenges quotidiens, streak et rappels.**

QuranJourney est une application mobile Flutter conçue pour accompagner la lecture quotidienne du Coran. Ce n'est pas un simple lecteur : c'est un outil de suivi spirituel qui rend votre progression visible, honnête et motivante — verset après verset, jour après jour.

---

## Table des matières

- [Présentation](#présentation)
- [Fonctionnalités](#fonctionnalités)
- [Stack technique](#stack-technique)
- [Structure du projet](#structure-du-projet)
- [Base de données](#base-de-données)
- [Source du texte coranique](#source-du-texte-coranique)
- [Installation et démarrage](#installation-et-démarrage)
- [Tests](#tests)
- [Conventions de code](#conventions-de-code)
- [Intention derrière l'application](#intention-derrière-lapplication)
- [Développement](#développement)

---

## Présentation

QuranJourney aide à installer une constance dans la lecture du Coran sans pression ni surcharge. L'application suit chaque verset lu, calcule votre streak (jours consécutifs), vous permet de vous fixer des **objectifs de lecture** sur plusieurs jours, vous propose des challenges quotidiens calibrés sur votre rythme, et vous envoie des rappels bienveillants.

L'accent est mis sur la lecture **verset par verset** : pas de défilement rapide pour « cocher une case », mais une progression consciente et mesurable.

---

## Fonctionnalités

### Lecture du Coran
- **Lecture verset par verset** en arabe (police **Amiri**) avec sens de lecture RTL.
- **Taille de police ajustable** (14 à 32 pt) via une barre de contrôle en bas de page.
- **Navigation par Sourate, Juz (30) et Hizb (60)** avec barre de progression détaillée.
- **Progression calculée en versets et en caractères** : lire Al-Baqara ne compte pas pour le même effort que lire Al-Kawthar. La Basmala (verset 0) est exclue du suivi.
- **Signet automatique** : l'application se souvient de votre dernière position (sourate + verset) et vous propose de reprendre là où vous vous êtes arrêté sur l'écran d'accueil.
- **Séparateurs visuels** Juz et Hizb intégrés dans la lecture d'une sourate.

### Objectifs de lecture
Se fixer un objectif, c'est choisir des juz à lire et une durée. L'application calcule ensuite la part à lire chaque jour.

- **Choix libre des juz**, consécutifs ou non (par exemple les juz 12, 17, 18, 19 et 20), et **durée de 1 à 31 jours** (raccourcis : 1 jour, 1 semaine, 2 semaines, 3 semaines, 1 mois). Un récapitulatif indique le nombre de versets, le nombre de pages par jour et les dates.
- **Extrait du jour** : la part quotidienne est calculée à partir des caractères restants divisés par les jours restants. Elle est composée de **versets entiers** : un verset n'est jamais coupé. Elle peut chevaucher deux sourates.
- **Rythme auto-ajusté** : l'extrait est figé pour la journée puis recalculé le lendemain. En retard, il s'allonge ; en avance, il raccourcit. Le dernier jour, il contient tout ce qui reste.
- **Lecture dédiée** : une page affiche l'extrait sourate par sourate, avec « Cocher les restants » et « Lire la suite » quand l'extrait est terminé : l'extrait suivant (de la taille d'une journée de demain) **remplace** l'extrait affiché. Les versets déjà lus restent comptés dans l'objectif mais ne sont plus montrés.
- **Mémoire propre à l'objectif**, sur le modèle des challenges : seuls les versets cochés via l'extrait font avancer l'objectif. À l'ouverture, les versets de l'extrait déjà cochés en lecture libre sont décochés, pour que l'extrait se lise comme une vraie relecture.
- **Suivi** : pourcentage d'avancement, jour N sur le total, jours restants et rythme (en avance, dans le rythme, en retard).
- **Un seul objectif actif à la fois**, avec abandon sur confirmation. L'**historique** conserve les objectifs terminés, expirés (date de fin dépassée) et abandonnés.
- **Accueil** : une carte affiche l'extrait du jour et l'avancement, ou invite à fixer un objectif.
- **Deux rappels par jour** : le matin, au premier passage à partir de 7h, tant que l'extrait du jour n'est pas terminé ; en fin d'après-midi, à partir de 17h, seulement si aucun verset de l'extrait n'a été coché aujourd'hui. Chaque rappel indique où reprendre et le nombre de jours restants. Un objectif créé après 7h ne déclenche pas de rappel du matin le jour même.

### Suivi et statistiques
- **Anneau de progression globale** (en % de caractères du Coran lus).
- **Compteurs** : sourates, Juz et Hizb complétés.
- **Streak journalier et record** de jours consécutifs de lecture.
- **Graphique des 7 derniers jours** (versets lus par jour).
- **Réinitialisation complète** de la progression depuis l'écran des statistiques (objectifs compris).
- **Mise à jour au retour dans l'application** : après une nuit en mémoire, les suggestions, le challenge, le verset du jour, l'extrait de l'objectif et le streak sont recalculés dès que l'application revient au premier plan.
- **Un verset compte une seule fois par jour** dans le journal de lecture, quelle que soit la façon de le lire : lecture libre, challenge, suggestion ou objectif. Décocher un verset ne retire jamais sa lecture du journal du jour.

### Challenges quotidiens
- **Un challenge par jour** : un bloc de versets (10 à 60 versets selon votre moyenne de lecture) est proposé sur une sourate.
- **Ordre des sourates par longueur réelle** (du plus court au plus long), pour commencer doucement.
- **Limite de 5 challenges par jour** pour éviter l'épuisement.
- **Cycle complet** : une fois tous les blocs de toutes les sourates proposés, le cycle se réinitialise.
- **Mode challenge dédié** : seuls les versets du bloc sont affichés (avec option d'afficher la sourate entière).

### Suggestions et rappels
- **Suggestions contextuelles** avec hadith et source :
  - Al-Kahf (vendredi)
  - Ya-Sin (matin)
  - Al-Mulk, As-Sajda, Al-Waqi'a (soir avant de dormir)
- **Verset du jour** tiré au sort de manière déterministe selon la date.
- **Notifications push** (Android via WorkManager, toutes les 20 minutes ; seule la permission d'afficher des notifications est demandée) :
  - Rappels de lecture (10h, 15h, 20h, 23h) si aucun verset lu aujourd'hui.
  - Rappel de streak à 21h.
  - Rappel de challenge à 14h.
  - Al-Kahf le vendredi matin (8h).
  - Notifications fixes : Ya-Sin à 5h30, Al-Kahf la nuit du vendredi, sourates de nuit à 21h30.
  - Jalons de streak célébrés : 7, 15, 30, 90, 180, 365 jours.
  - Rappels d'objectif : matin (dès 7h) et fin d'après-midi (dès 17h, si rien n'est lu).

---

## Stack technique

| Couche | Technologie |
|--------|-------------|
| UI | Flutter + `material_ui`, `cupertino_icons` |
| Gestion d'état | Riverpod (`flutter_riverpod` ^3.5) |
| Navigation | GoRouter (`go_router` ^18.2) avec `StatefulShellRoute` et BottomNavigationBar (5 onglets) |
| Base de données locale | SQLite via `sqflite` + `sqflite_common_ffi` |
| Préférences | `shared_preferences` |
| Notifications | `flutter_local_notifications` + `workmanager` (tâche périodique Android) |
| Tests | `flutter_test` (unitaires, base SQLite temporaire, widgets) |

---

## Structure du projet

```
lib/
├── main.dart                 # Point d'entrée, init DB, notifications, WorkManager
├── router/
│   └── app_router.dart       # Déclaration des routes GoRouter
├── theme/
│   └── app_theme.dart        # Thème visuel (couleurs, typographies)
├── models/                   # Modèles de données
│   ├── surah.dart            # Sourate, progression, caractères
│   ├── verse.dart            # Verset, état lu/non lu
│   ├── juz.dart              # Juz et vérification de complétion
│   ├── hizb.dart             # Hizb et vérification de complétion
│   ├── range_point.dart      # Point (sourate, verset)
│   ├── goal.dart             # Objectif (juz, dates, état)
│   └── daily_aggregate.dart  # Agrégat quotidien
├── providers/                # État global Riverpod
│   ├── quran_provider.dart   # Chargement du Coran + mise à jour versets
│   ├── progress_provider.dart# Streak, lecture du jour, logs, cochage (libre, challenge, objectif), reset
│   ├── challenge_provider.dart# Gestion des challenges quotidiens
│   ├── goal_provider.dart    # Objectif actif, extrait du jour, avancement, historique
│   ├── settings_provider.dart# Taille de police
│   ├── clock_provider.dart   # Horloge de l'app (remplaçable dans les tests)
│   ├── resume_refresh_provider.dart# Rafraîchissement au retour dans l'app / au changement de jour
│   ├── daily_verse_provider.dart# Verset du jour
│   ├── suggestions_provider.dart# Suggestions contextuelles
│   └── chars_progress_provider.dart# Progression en caractères
├── screens/                  # Écrans de l'application
│   ├── main_shell.dart       # Shell avec BottomNavigationBar (5 onglets)
│   ├── lecture/              # Accueil, liste sourates, lecture, Juz, Hizb
│   ├── challenge/            # Page challenges, ordre des sourates
│   ├── goal/                 # Onglet Objectif (création, suivi) et lecture de l'extrait
│   ├── stats/                # Statistiques et graphiques
│   └── about/                # À propos, sources, intention
├── database/                 # Couche persistence
│   ├── database_helper.dart  # Helper SQLite (12 tables, version 4, migrations)
│   └── repositories/         # Repositories verset, log, agrégat, état, challenges, objectifs
├── utils/                    # Services métier
│   ├── challenge_service.dart# Création et sélection des blocs de challenge
│   ├── goal_planner.dart     # Logique pure des objectifs : séquence, extrait du jour, rythme
│   ├── goal_format.dart      # Textes d'affichage des objectifs (logique pure)
│   ├── goal_notification_planner.dart# Décision des rappels d'objectif (logique pure)
│   ├── suggestion_service.dart# Suggestions de sourates selon le moment
│   ├── notification_service.dart# Notification de bienvenue
│   └── notification_worker.dart# Callback WorkManager (rappels conditionnels)
└── widgets/                  # Composants réutilisables
    ├── verse_card.dart       # Carte d'un verset (toggle lu/non lu)
    ├── suggestion_card.dart  # Carte de suggestion de sourate
    ├── goal_home_card.dart   # Carte d'objectif de l'accueil
    ├── resume_observer.dart  # Détecte le retour de l'app au premier plan
    └── font_size_bar.dart    # Barre de réglage de la taille de police

test/                         # Tests (voir la section Tests)
```

---

## Base de données

L'application utilise une base SQLite locale (`quran_journey.db`, version 4) avec les tables suivantes :

| Table | Rôle |
|-------|------|
| `verse_progress` | État lu/non lu de chaque verset (clé primaire surah + verse) |
| `verse_events` | Historique des toggles (timestamp, source: free / challenge / batch / goal) |
| `reading_log` | Log des versets lus par jour, une ligne par (date, sourate, verset) : stats et streak |
| `daily_aggregates` | Compteurs quotidiens (versets, challenges, adhkar, streak) |
| `app_state` | Stockage clé/valeur (streak, dernière position, compteurs challenges, etc.) |
| `challenge_blocks` | Blocs de challenge créés (sourate, début, fin, date, complété) |
| `challenge_verse_reads` | Versets cochés dans le cadre d'un challenge |
| `challenge_events` | Historique création / achèvement de challenges |
| `adhkar_events` | Table créée (adhkar), non exploitée dans le code actuel |
| `goals` | Objectifs : juz choisis, dates de début et de fin, état (actif, terminé, expiré, abandonné) |
| `goal_verse_reads` | Versets cochés dans le cadre d'un objectif, avec la date de la coche |
| `goal_extracts` | Extrait du jour de chaque objectif (début et fin), figé pour la journée |

La migration vers la version 4 ajoute uniquement les trois tables des objectifs : aucune table existante n'est modifiée ni supprimée.

---

## Source du texte coranique

Le texte du Coran utilisé dans cette application provient du **Tanzil Project** (fichier quran-uthmani), transformé en format JSON pour l'intégration dans l'application.

Conformément aux conditions d'utilisation du Tanzil Project, toute redistribution du texte doit mentionner la source et inclure un lien vers [tanzil.net](https://tanzil.net).

Les hadiths associés aux suggestions proviennent de sources classiques (Al-Hakim, Al-Albani, Darimi, Tirmidhi, Ahmad, Ibn Masoud).

---

## Installation et démarrage

### Prérequis
- [Flutter SDK](https://docs.flutter.dev/get-started/install) avec un SDK Dart ≥ 3.14.2 (voir `environment` dans `pubspec.yaml`)
- Un émulateur Android/iOS ou un appareil physique

### Lancer l'application

```bash
# Cloner le dépôt
git clone https://github.com/AN-DevEngineer/quran_journey.git
cd quran_journey

# Récupérer les dépendances
flutter pub get

# Lancer l'application
flutter run
```

### Générer les icônes et splash screen (optionnel)

Le projet contient les configurations pour `flutter_launcher_icons` et `flutter_native_splash` (commentées dans `pubspec.yaml`). Décommentez et exécutez si nécessaire :

```bash
flutter pub run flutter_launcher_icons
flutter pub run flutter_native_splash:create
```

---

## Tests

Le dossier `test/` contient plus d'une centaine de tests :

| Fichier | Ce qu'il vérifie |
|---------|------------------|
| `models_test.dart` | Modèles `Surah` et `Juz` : comptage des versets, exclusion de la Basmala, progression |
| `daily_verse_test.dart` | Sélection déterministe du verset du jour |
| `goal_planner_test.dart` | Logique pure des objectifs : juz non consécutifs, versets jamais coupés, extrait du jour, rythme, simulation sur 21 jours |
| `goal_format_test.dart` | Textes d'affichage (extrait, juz, durées, dates, pages par jour) |
| `goal_model_test.dart` | Modèle `Goal` (enregistrement des juz, aller-retour avec la base) |
| `goal_database_test.dart` | **Migration v3 → v4 avec des données conservées**, dépôts des objectifs (base SQLite temporaire) |
| `goal_provider_test.dart` | Parcours complet d'un objectif : création, cochage, décochage, « Lire la suite », fin, abandon, expiration |
| `goal_screens_test.dart` | Onglet Objectif et carte d'accueil (widgets, providers simulés) |
| `goal_notification_planner_test.dart` | Rappels d'objectif : fenêtres 7h et 17h, une fois par jour, pas de doublon, textes ; vérifie aussi que le worker se compile |
| `streak_test.dart` | Streak : conservé hier ou aujourd'hui, remis à 0 dès le chargement après un jour manqué, incrémenté une seule fois par jour (base SQLite temporaire) |
| `resume_refresh_test.dart` | Rafraîchissement au retour dans l'app avec une horloge simulée (même jour, nouveau jour, plusieurs jours), observateur de cycle de vie, création automatique du challenge ; vérifie aussi que `main.dart` se compile |
| `assets_test.dart` | Ressources indispensables présentes : 114 sourates et 6 236 versets, 30 juz et 60 hizb, ordre des sourates, image de l'accueil |
| `goal_read_page_test.dart` | Page de lecture de l'extrait (affichage, cochage, « Cocher les restants », fin d'extrait) |

Lancer les tests :

```bash
flutter test
```

Les tests de base de données utilisent un fichier SQLite temporaire, jamais la base de l'application. Sous Linux, ils ont besoin de la bibliothèque système SQLite :

```bash
sudo apt install libsqlite3-dev
```

---

## Conventions de code

- **Imports** : toujours en `package:quran_journey/...`, jamais de chemin relatif (`../`). L'interface utilise `package:material_ui/material_ui.dart`.
- **Navigation** : `context.go` pour la barre de navigation du bas ; `context.push` pour les boutons de l'accueil.
- **Règle de comptage** : un verset compte une fois par jour dans `reading_log`, quel que soit le chemin de lecture (libre, challenge, suggestion, objectif). Décocher ne retire jamais le journal.
- **Temps injectable** : le jour et l'heure passent par `clockProvider` quand un changement de jour doit pouvoir être testé.
- **Ressources** : le dossier `assets/data/` est embarqué en entier dans l'application. N'y garder que les fichiers utilisés (`quran.json`, `juz_hizb.json`, `surah_order.json`) ; `assets_test.dart` vérifie leur présence.
- **Logique pure d'abord** : les calculs (extrait, rythme, textes) sont écrits sans accès à la base ni widget, pour être testés avec `flutter test`.

---

## Intention derrière l'application

Cette application a été construite avec une intention sincère : faciliter la lecture du Coran et maintenir une constance dans cet acte d'adoration. Elle rend la triche difficile en imposant une lecture verset par verset, et valorise l'effort réel grâce au comptage en caractères.

> « وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا »  
> « Et récite le Coran d'une récitation posée. » — Sourate Al-Muzzammil, verset 4

Qu'Allah accepte cet effort et en fasse un bénéfice.

---

## Développement

Cette application a été développée avec l'aide de **Claude**, l'assistant d'IA d'[Anthropic](https://www.anthropic.com). Les évolutions avancent par étapes, chacune validée par les tests automatisés (`flutter test`).

---

*Développé avec Flutter par AN-DevEngineer, avec l'aide de Claude (Anthropic). Version 1.0.0+1.*