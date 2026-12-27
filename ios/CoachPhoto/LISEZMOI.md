# Coach photo, application iPhone

Reçoit chaque photo du Canon EOS R6 Mark II par Wi-Fi, l'analyse aussitôt et propose les réglages suivants.

## Installer
1. Installe Xcode depuis l'App Store du Mac.
2. Ouvre `CoachPhoto.xcodeproj`.
3. Dans la cible CoachPhoto, onglet « Signing & Capabilities », choisis ton compte Apple dans « Team ». Si Xcode refuse l'identifiant, change `fr.coachphoto.r6` pour un nom à toi.
4. Branche l'iPhone, choisis-le en haut de la fenêtre, puis clique sur ▶.
5. Sur l'iPhone, accepte le mode développeur et le certificat si on te le demande.

Avec un compte Apple gratuit, l'app est à réinstaller tous les 7 jours.

## Coach détaillé
Crée une clé API sur https://platform.claude.com et colle-la dans Réglages. Elle reste dans le trousseau de l'iPhone. L'usage est payant et séparé d'un abonnement Claude. Sans clé, l'analyse immédiate de l'iPhone fonctionne quand même.

## Relier le Canon
Le pilotage passe par la Camera Control API (CCAPI) de Canon, à activer une fois. L'aide de l'app donne les étapes.

## Code
- `CoachPhoto/Moteur` : protocole Canon, lecture EXIF, mesures, appel à Claude. Testé par `swift test`.
- `CoachPhoto/App` : écrans, reconnaissance du sujet, trousseau.
