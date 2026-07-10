/// Asset paths and the catalogue of volcanic objects used in the game.
class A {
  A._();

  static const String _add = 'assets/Heat_Slide_additional_assets';
  static const String _game = 'assets/Heat_Slide_gameplay_assets';

  static const String logo = '$_add/Game_Name.webp';

  // Loading / gray-shell backgrounds
  static const String verticalLoading = '$_add/Vertical_Loading_Screen.webp';
  static const String horizontalLoading = '$_add/Horizontal_Loading_Screen.webp';
  static const String verticalNoWifi = '$_add/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoWifi = '$_add/Horizontal_Nowifi_Screen.webp';
  static const String verticalNotifications =
      '$_add/Vertical_Notifications_Screen.webp';
  static const String horizontalNotifications =
      '$_add/Horizontal_Notifications_Screen.webp';

  static const List<String> backgrounds = [
    '$_game/bg1_asset.webp',
    '$_game/bg2_asset.webp',
    '$_game/bg3_asset.webp',
  ];

  /// Full list of assets to precache during the loading screen.
  static const List<String> shellArt = <String>[
    logo,
    verticalLoading,
    horizontalLoading,
    verticalNoWifi,
    horizontalNoWifi,
    verticalNotifications,
    horizontalNotifications,
  ];
}

/// A single collectible volcanic object shown during gameplay.
class GameObject {
  final String id;
  final String name;
  final String asset;

  const GameObject({required this.id, required this.name, required this.asset});
}

const List<GameObject> kObjects = [
  GameObject(
    id: 'lava_crystal',
    name: 'Lava Crystal',
    asset: 'assets/Heat_Slide_gameplay_assets/glowing_volcanic_lava_crystal_asset.webp',
  ),
  GameObject(
    id: 'energy_core',
    name: 'Energy Core',
    asset: 'assets/Heat_Slide_gameplay_assets/volcano_energy_core_crystal_asset.webp',
  ),
  GameObject(
    id: 'obsidian_fragment',
    name: 'Obsidian Fragment',
    asset: 'assets/Heat_Slide_gameplay_assets/obsidian_fragment_asset.webp',
  ),
  GameObject(
    id: 'obsidian_rock',
    name: 'Obsidian Rock',
    asset: 'assets/Heat_Slide_gameplay_assets/volcanic_obsidian_rock_asset.webp',
  ),
  GameObject(
    id: 'lava_stone',
    name: 'Lava Stone',
    asset: 'assets/Heat_Slide_gameplay_assets/lava_stone_asset.webp',
  ),
  GameObject(
    id: 'fossil_stone',
    name: 'Fossil Stone',
    asset: 'assets/Heat_Slide_gameplay_assets/mysterious_volcanic_fossil_stone_asset.webp',
  ),
  GameObject(
    id: 'ancient_artifact',
    name: 'Ancient Artifact',
    asset: 'assets/Heat_Slide_gameplay_assets/ancient_volcanic_artifact_asset.webp',
  ),
];
