# QuranJourney

> **Votre compagnon de lecture du Coran : suivi de progression, challenges quotidiens, streak et rappels.**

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
- [Intention derrière l'application](#intention-derrière-lapplication)

---

## Présentation

QuranJourney aide à installer une constance dans la lecture du Coran sans pression ni surcharge. L'application suit chaque verset lu, calcule votre streak (jours consécutifs), vous propose des challenges quotidiens calibrés sur votre rythme, et vous envoie des rappels bienveillants.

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

### Suivi et statistiques
- **Anneau de progression globale** (en % de caractères du Coran lus).
- **Compteurs** : sourates, Juz et Hizb complétés.
- **Streak journalier et record** de jours consécutifs de lecture.
- **Graphique des 7 derniers jours** (versets lus par jour).
- **Réinitialisation complète** de la progression depuis l'écran des statistiques.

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
- **Notifications push** (Android via WorkManager, toutes les 20 minutes) :
  - Rappels de lecture (10h, 15h, 20h, 23h) si aucun verset lu aujourd'hui.
  - Rappel de streak à 21h.
  - Rappel de challenge à 14h.
  - Al-Kahf le vendredi matin (8h).
  - Notifications fixes : Ya-Sin à 5h30, Al-Kahf la nuit du vendredi, sourates de nuit à 21h30.
  - Jalons de streak célébrés : 7, 15, 30, 90, 180, 365 jours.

---

## Stack technique

| Couche | Technologie |
|--------|-------------|
| UI | Flutter + `material_ui`, `cupertino_icons` |
| Gestion d'état | Riverpod (`flutter_riverpod` ^3.5) |
| Navigation | GoRouter (`go_router` ^18.2) avec `StatefulShellRoute` et BottomNavigationBar |
| Base de données locale | SQLite via `sqflite` + `sqflite_common_ffi` |
| Préférences | `shared_preferences` |
| Notifications | `flutter_local_notifications` + `workmanager` (tâche périodique Android) |
| Fuseaux horaires | `timezone` |
| Tests | `flutter_test` |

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
│   └── daily_aggregate.dart  # Agrégat quotidien
├── providers/                # État global Riverpod
│   ├── quran_provider.dart   # Chargement du Coran + mise à jour versets
│   ├── progress_provider.dart# Streak, lecture du jour, logs, reset
│   ├── challenge_provider.dart# Gestion des challenges quotidiens
│   ├── settings_provider.dart# Taille de police, mode de lecture
│   ├── daily_verse_provider.dart# Verset du jour
│   ├── suggestions_provider.dart# Suggestions contextuelles
│   └── chars_progress_provider.dart# Progression en caractères
├── screens/                  # Écrans de l'application
│   ├── main_shell.dart       # Shell avec BottomNavigationBar (4 onglets)
│   ├── lecture/              # Accueil, liste sourates, lecture, Juz, Hizb
│   ├── challenge/            # Page challenges, ordre des sourates
│   ├── stats/                # Statistiques et graphiques
│   └── about/                # À propos, sources, intention
├── database/                 # Couche persistence
│   ├── database_helper.dart  # Helper SQLite (9 tables, version 3)
│   └── repositories/         # Repositories verset, log, agrégat, état, challenges
├── utils/                    # Services métier
│   ├── challenge_service.dart# Création et sélection des blocs de challenge
│   ├── suggestion_service.dart# Suggestions de sourates selon le moment
│   ├── notification_service.dart# Notification de bienvenue
│   └── notification_worker.dart# Callback WorkManager (rappels conditionnels)
└── widgets/                  # Composants réutilisables
    ├── verse_card.dart       # Carte d'un verset (toggle lu/non lu)
    ├── suggestion_card.dart  # Carte de suggestion de sourate
    └── font_size_bar.dart    # Barre de réglage de la taille de police
```

---

## Base de données

L'application utilise une base SQLite locale (`quran_journey.db`, version 3) avec les tables suivantes :

| Table | Rôle |
|-------|------|
| `verse_progress` | État lu/non lu de chaque verset (clé primaire surah + verse) |
| `verse_events` | Historique des toggles (timestamp, source: free / challenge / batch) |
| `reading_log` | Log des versets lus par jour (stats et streak) |
| `daily_aggregates` | Compteurs quotidiens (versets, challenges, adhkar, streak) |
| `app_state` | Stockage clé/valeur (streak, dernière position, compteurs challenges, etc.) |
| `challenge_blocks` | Blocs de challenge créés (sourate, début, fin, date, complété) |
| `challenge_verse_reads` | Versets cochés dans le cadre d'un challenge |
| `challenge_events` | Historique création / achèvement de challenges |
| `adhkar_events` | Table créée (adhkar), non exploitée dans le code actuel |

---

## Source du texte coranique

Le texte du Coran utilisé dans cette application provient du **Tanzil Project** (fichier quran-uthmani), transformé en format JSON pour l'intégration dans l'application.

Conformément aux conditions d'utilisation du Tanzil Project, toute redistribution du texte doit mentionner la source et inclure un lien vers [tanzil.net](https://tanzil.net).

Les hadiths associés aux suggestions proviennent de sources classiques (Al-Hakim, Al-Albani, Darimi, Tirmidhi, Ahmad, Ibn Masoud).

---

## Installation et démarrage

### Prérequis
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.14.2+)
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

Deux fichiers de tests unitaires sont présents dans le dossier `test/` :

- `models_test.dart` : teste la logique des modèles `Surah` et `Juz` (comptage des versets, exclusion de la Basmala, progression).
- `daily_verse_test.dart` : teste la sélection déterministe du verset du jour.

Lancer les tests :

```bash
flutter test
```

---

## Intention derrière l'application

Cette application a été construite avec une intention sincère : faciliter la lecture du Coran et maintenir une constance dans cet acte d'adoration. Elle rend la triche difficile en imposant une lecture verset par verset, et valorise l'effort réel grâce au comptage en caractères.

> « وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا »  
> « Et récite le Coran d'une récitation posée. » — Sourate Al-Muzzammil, verset 4

Qu'Allah accepte cet effort et en fasse un bénéfice.

---

*Développé avec Flutter par AN-DevEngineer. Version 1.0.0+1.*
